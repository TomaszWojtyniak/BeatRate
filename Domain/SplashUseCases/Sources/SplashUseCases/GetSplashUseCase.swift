//
//  GetSplashUseCase.swift
//  SplashUseCases
//
//  Created by Tomasz Wojtyniak on 11/09/2025.
//

import Foundation
import MusicRepository
import SpotifyService
import HomeRepository
import LoginRepository
import SwiftDataManager
import LoginUseCases
import CoreApp
import Models
import Analytics
import OSLog
import AuthenticationServices
// Re-exported so Presentation can build the credential without depending on Data.
@_exported import struct FirebaseService.AppleSignInCredential

public protocol GetSplashUseCaseProtocol: Sendable {
    func getCachedSections() async throws -> [HomeSection]
    func fetchHomeSections() async throws -> [HomeSection]
    func authorizeMusicKit() async -> Bool
    func isMusicKitAuthorizationDetermined() async -> Bool
    /// Moves what a guest chose and rated on this device to the account they signed in to.
    func adoptGuestData() async
    func hydrateMainMusicPlayer() async -> Bool
    func verifySpotifyConnection() async -> SpotifyConnectionState
    func refreshSpotifyPremium(_ premium: SpotifyPremiumStatus) async
    func cacheSections(_ sections: [HomeSection]) async throws
    func isCacheValid() async -> Bool
    func isUserLoggedIn() async -> Bool
    func areCredentialsValid() async -> Bool
    func logout() async throws
    func getCurrentNonce() async -> String
    func deleteAccount(credential: AppleSignInCredential) async throws
}

/// The Keychain calls splash makes, so tests don't touch the real Keychain.
nonisolated public protocol AppleCredentialStore: Sendable {
    func loadAppleUserID() async throws -> String?
    func deleteAppleUserID() async throws
    func deleteSpotifyTokens() async throws
}

extension KeychainManager: AppleCredentialStore {}

public actor GetSplashUseCase: GetSplashUseCaseProtocol {
    private let musicRepository: MusicRepositoryProtocol
    private let homeRepository: HomeRepositoryProtocol
    private let loginRepository: LoginRepositoryProtocol
    private let swiftDataManager: SwiftDataManagerProtocol
    private let getLoginUseCase: GetLoginUseCaseProtocol
    private let keychainManager: any AppleCredentialStore
    private let credentialState: @Sendable (String) async -> ASAuthorizationAppleIDProvider.CredentialState
    private let sessionManager: SessionManager
    private let musicPlayerManager: MusicPlayerManager
    private let userDefaultsManager: UserDefaultsManager

    public init(
        musicRepository: MusicRepositoryProtocol,
        homeRepository: HomeRepositoryProtocol,
        loginRepository: LoginRepositoryProtocol,
        swiftDataManager: SwiftDataManagerProtocol,
        getLoginUseCase: GetLoginUseCaseProtocol,
        sessionManager: SessionManager,
        musicPlayerManager: MusicPlayerManager,
        userDefaultsManager: UserDefaultsManager,
        credentialStore: any AppleCredentialStore,
        credentialState: @escaping @Sendable (String) async -> ASAuthorizationAppleIDProvider.CredentialState
    ) {
        self.credentialState = credentialState
        self.musicRepository = musicRepository
        self.homeRepository = homeRepository
        self.loginRepository = loginRepository
        self.swiftDataManager = swiftDataManager
        self.getLoginUseCase = getLoginUseCase
        self.keychainManager = credentialStore
        self.sessionManager = sessionManager
        self.musicPlayerManager = musicPlayerManager
        self.userDefaultsManager = userDefaultsManager
    }
    
    public func getCachedSections() async throws -> [HomeSection] {
        return try await swiftDataManager.getCachedSections()
    }
    
    public func fetchHomeSections() async throws -> [HomeSection] {
        return try await homeRepository.fetchHomeSections()
    }
    
    public func authorizeMusicKit() async -> Bool {
        let result = await musicRepository.requestMusicAuthorization()
        return await result.isAuthorized
    }

    public func isMusicKitAuthorizationDetermined() async -> Bool {
        await musicRepository.isMusicKitAuthorizationDetermined()
    }

    public func verifySpotifyConnection() async -> SpotifyConnectionState {
        await musicRepository.verifySpotifyConnection()
    }

    /// Writes a freshly observed premium status to the profile. Called on every
    /// launch from the connection check, so upgrading to Premium is picked up
    /// without reconnecting. Unknown is ignored rather than written.
    public func refreshSpotifyPremium(_ premium: SpotifyPremiumStatus) async {
        guard let isPremium = premium.isPremium else { return }
        do {
            guard let userId = try await swiftDataManager.getCurrentUserId() else { return }
            let existingProfile = try await getLoginUseCase.getUserProfile(userId: userId)
            guard existingProfile?.hasSpotifyPremium != isPremium else { return }

            let updatedProfile = FirebaseUserProfile(
                email: existingProfile?.email,
                firstName: existingProfile?.firstName,
                lastName: existingProfile?.lastName,
                hasAppleMusicSubscription: existingProfile?.hasAppleMusicSubscription,
                hasSpotifyConnection: existingProfile?.hasSpotifyConnection,
                hasSpotifyPremium: isPremium,
                mainMusicPlayer: existingProfile?.mainMusicPlayer
            )
            try await loginRepository.saveUserProfile(userId: userId, profile: updatedProfile)
            Logger.splash.info("Spotify premium refreshed to \(isPremium)")
        } catch {
            Logger.splash.error("Failed to refresh Spotify premium: \(error)")
        }
    }

    /// Nothing happens for a guest, or when there is nothing to move. What fails to upload
    /// stays on the device for the next launch.
    public func adoptGuestData() async {
        guard let userId = (try? await swiftDataManager.getCurrentUserId()) ?? nil else { return }
        await adoptGuestPlayer(userId: userId)
        await uploadGuestRatings()
    }

    /// The player picked on this device just now wins over an older one in the profile.
    private func adoptGuestPlayer(userId: String) async {
        guard let player = userDefaultsManager.mainMusicPlayer(for: UserDefaultsManager.guestId) else { return }
        userDefaultsManager.removeMainMusicPlayer(for: UserDefaultsManager.guestId)
        await musicPlayerManager.set(player, for: userId)
        do {
            let existing = try await getLoginUseCase.getUserProfile(userId: userId)
            let music = await musicRepository.requestMusicAuthorization()
            let hasSpotify = await musicRepository.hasStoredSpotifySession()
            let profile = await FirebaseUserProfile(
                email: existing?.email,
                firstName: existing?.firstName,
                lastName: existing?.lastName,
                hasAppleMusicSubscription: music.isAuthorized ? music.hasSubscription : existing?.hasAppleMusicSubscription,
                hasSpotifyConnection: hasSpotify ? true : existing?.hasSpotifyConnection,
                hasSpotifyPremium: existing?.hasSpotifyPremium,
                mainMusicPlayer: player.rawValue
            )
            try await loginRepository.saveUserProfile(userId: userId, profile: profile)
        } catch {
            // As in Settings: the device has the choice, the profile is only its copy.
            CrashLogger.log("Failed to sync the guest's player: \(error)", to: .splash)
        }
    }

    /// A rating the account already has wins: the user gave it with the album's page open,
    /// maybe long ago, and the onboarding must not replace it silently.
    private func uploadGuestRatings() async {
        // Oldest first, so the account lists them in the order they were given.
        for guest in userDefaultsManager.guestRatings.reversed() {
            let album = guest.album
            do {
                if try await homeRepository.getUserRating(albumId: album.id) == nil {
                    try await homeRepository.saveAlbumRating(albumId: album.id, rating: guest.rating,
                                                             albumMetadata: (artist: album.artist, title: album.title))
                }
                userDefaultsManager.guestRatings.removeAll { $0.album.id == album.id }
            } catch {
                CrashLogger.report("GuestRatings", "upload of \(album.id) failed: \(error)", to: .splash)
            }
        }
    }

    public func hydrateMainMusicPlayer() async -> Bool {
        let userId: String
        do {
            guard let id = try await swiftDataManager.getCurrentUserId() else {
                await musicPlayerManager.hydrate(for: UserDefaultsManager.guestId)
                return await musicPlayerManager.current != nil
            }
            userId = id
        } catch {
            return false
        }

        if userDefaultsManager.mainMusicPlayer(for: userId) != nil {
            await musicPlayerManager.hydrate(for: userId)
            return true
        }

        // Local cache is empty — consult the Firebase profile.
        let profile: FirebaseUserProfile?
        do {
            profile = try await getLoginUseCase.getUserProfile(userId: userId)
        } catch {
            // Transient failure (e.g. cold-launch network blip). Don't bounce the user
            // into the picker — they may have a saved choice in Firebase we just can't
            // reach right now. Treat as "already picked"; next launch will retry.
            Logger.splash.warning("hydrateMainMusicPlayer: profile fetch failed (\(error)); skipping picker")
            return true
        }

        guard let raw = profile?.mainMusicPlayer,
              let player = Models.MusicPlayer(rawValue: raw) else {
            return false
        }

        await musicPlayerManager.set(player, for: userId)
        return true
    }
    
    public func cacheSections(_ sections: [HomeSection]) async throws {
        try await swiftDataManager.cacheSections(sections)
    }
    
    public func isCacheValid() async -> Bool {
        return await swiftDataManager.isCacheValid()
    }
    
    /// Authoritative login state, read straight from local storage.
    ///
    /// Splash needs this rather than the mirrored `SessionManager.isLoggedIn`,
    /// because the splash starts while `AppNavigator` is still reading the initial login status
    /// on cold launch and would otherwise see a stale `false` for a signed-in user.
    public func isUserLoggedIn() async -> Bool {
        if await swiftDataManager.isUserLoggedIn() { return true }
        return await restoreLoginFromDurableState()
    }

    /// The `isLoggedIn` flag lives in the SwiftData cache store, which
    /// `SwiftDataManager` deletes and rebuilds when it will not open. The
    /// Keychain Apple ID and Firebase's own session both survive that, so a
    /// missing row means "cache was reset", not "signed out" — rebuild it
    /// rather than silently demoting a signed-in user to guest, which would
    /// strand their ratings behind a nil user id.
    private func restoreLoginFromDurableState() async -> Bool {
        let storedAppleID = (try? await keychainManager.loadAppleUserID()) ?? nil
        guard storedAppleID != nil else {
            return false
        }
        guard let userId = await loginRepository.currentFirebaseUserId() else {
            Logger.splash.info("No Firebase session to restore — staying in guest mode")
            return false
        }

        do {
            try await swiftDataManager.setUserLoggedIn(userId: userId)
            Logger.splash.notice("Rebuilt the local login row after a cache-store reset")
            return true
        } catch {
            CrashLogger.log("Could not rebuild the login row: \(error.localizedDescription)", to: .splash)
            return false
        }
    }

    public func areCredentialsValid() async -> Bool {
        do {
            if try await checkUserCredentials() {
                return true
            } else {
                await forceLogout()
                return false
            }
        } catch {
            await forceLogout()
            return false
        }
    }

    /// Logs the user out after their Apple credentials turn out to be gone.
    ///
    /// This is not user-initiated, but it has to tear down exactly as much as
    /// `logout()` does — a partial version left the Firebase session live and, more
    /// visibly, left `MusicPlayerManager.current` holding the departing user's
    /// player, so the next account silently inherited it and never saw the
    /// onboarding picker. Delegate rather than maintain a second logout path.
    ///
    /// The error is absorbed rather than propagated — `areCredentialsValid()` answers
    /// `false` either way and there's no user action to offer — but it must be logged.
    /// A silent failure here leaves a half-torn-down session (Firebase still signed in,
    /// Keychain entries alive) with nothing in the logs to explain it.
    private func forceLogout() async {
        do {
            try await logout()
        } catch {
            CrashLogger.log("Forced logout after credential revocation failed: \(error)", to: .splash)
        }
    }

    private func checkUserCredentials() async throws -> Bool {
        // Get Apple user ID from Keychain (not Firebase userId)
        guard let appleUserID = try await keychainManager.loadAppleUserID() else {
            // No Apple user ID in Keychain - user not logged in with Apple
            return false
        }

        switch await credentialState(appleUserID) {
        case .authorized:
            // Credentials are valid
            return true
        case .revoked:
            // User revoked access
            return false
        case .notFound:
            // Credentials not found
            return false
        case .transferred:
            // Credentials transferred to another device
            return false
        @unknown default:
            // Unknown state
            return false
        }
    }
    
    public nonisolated static func fetchAppleIDCredentialState(for userId: String) async -> ASAuthorizationAppleIDProvider.CredentialState {
        #if targetEnvironment(simulator)
        // The simulator is never a trusted device, so it answers `.revoked` (AKAuthenticationError
        // -7084) for a valid account too, and every sign-in would end in a logout at once.
        return .authorized
        #else
        return await withCheckedContinuation { continuation in
            let provider = ASAuthorizationAppleIDProvider()
            provider.getCredentialState(forUserID: userId) { state, _ in
                continuation.resume(returning: state)
            }
        }
        #endif
    }

    public func getCurrentNonce() async -> String {
        await loginRepository.getCurrentNonce()
    }

    /// Deletes the account remotely (Apple token revoke + Firebase user + RTDB
    /// data) then reuses `logout()` for the identical local teardown.
    public func deleteAccount(credential: AppleSignInCredential) async throws {
        // Without a userId nothing can be deleted remotely — fail loudly instead
        // of logging out and reporting a deletion that never happened.
        guard let userId: String = (try? await swiftDataManager.getCurrentUserId()) ?? nil else {
            CrashLogger.log("Account deletion attempted with no current user id", to: .splash)
            throw LoginError.wrongData
        }
        try await loginRepository.deleteAccount(userId: userId, credential: credential)
        try await logout()
    }

    public func logout() async throws {
        // Flag the intent before the state change lands, so the Account tab
        // doesn't auto-raise the sign-in sheet the moment we drop to guest.
        await sessionManager.userDidLogout()
        // Capture the current userId BEFORE wiping local storage, so we can clear
        // their per-user UserDefaults entries below. `try?` on a throwing call that
        // returns `String?` produces `String??` — collapse to `String?` with `?? nil`.
        let userId: String? = (try? await swiftDataManager.getCurrentUserId()) ?? nil

        // Step 1: Sign out from Firebase
        try await loginRepository.signOut()

        // Step 2: Clear the Keychain
        try await keychainManager.deleteAppleUserID()
        try await keychainManager.deleteSpotifyTokens()

        // Step 3: Invalidate cached user ID in HomeRepository
        await homeRepository.invalidateUserCache()

        // Step 4: Set user as logged out in local storage
        try await swiftDataManager.setUserLoggedOut()

        // Step 5: Clear the main music player flag for this user.
        if let userId {
            userDefaultsManager.removeMainMusicPlayer(for: userId)
            await musicPlayerManager.clear(for: userId)
        }
    }
}

