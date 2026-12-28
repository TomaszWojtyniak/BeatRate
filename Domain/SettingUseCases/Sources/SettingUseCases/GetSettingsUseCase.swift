//
//  GetSettingsUseCase.swift
//  SettingUseCases
//
//  Created by Tomasz Wojtyniak on 19/02/2026.
//

import LoginUseCases
import SwiftDataManager
import MusicRepository
import CoreApp
import Models

public protocol GetSettingsUseCaseProtocol: Sendable {
    func loadAppleMusicStatus() async throws -> Bool
    func loadSpotifyStatus() async throws -> Bool
    func getMainMusicPlayer() async throws -> MusicPlayer?
}

public actor GetSettingsUseCase: GetSettingsUseCaseProtocol {
    private let getLoginUseCase: GetLoginUseCaseProtocol
    private let swiftDataManager: SwiftDataManagerProtocol
    private let musicRepository: MusicRepositoryProtocol
    private let musicPlayerManager: MusicPlayerManager
    private let userDefaultsManager: UserDefaultsManager

    public init(getLoginUseCase: GetLoginUseCaseProtocol,
                swiftDataManager: SwiftDataManagerProtocol,
                musicRepository: MusicRepositoryProtocol,
                musicPlayerManager: MusicPlayerManager,
                userDefaultsManager: UserDefaultsManager) {
        self.getLoginUseCase = getLoginUseCase
        self.swiftDataManager = swiftDataManager
        self.musicRepository = musicRepository
        self.musicPlayerManager = musicPlayerManager
        self.userDefaultsManager = userDefaultsManager
    }

    public func loadAppleMusicStatus() async throws -> Bool {
        guard let userId = try await swiftDataManager.getCurrentUserId() else {
            return false
        }
        let profile = try await getLoginUseCase.getUserProfile(userId: userId)
        let firebaseFlag = profile?.hasAppleMusicSubscription == true
        let localAuth = await musicRepository.isAppleMusicAuthorized()
        return firebaseFlag && localAuth
    }

    /// Local only — no network. Settings must not fire a Spotify request every
    /// time it opens. The Firebase flag says the user connected; the Keychain
    /// says we still hold credentials for them.
    /// A guest has no profile, so for them the credentials alone say it.
    public func loadSpotifyStatus() async throws -> Bool {
        guard let userId = try await swiftDataManager.getCurrentUserId() else {
            return await musicRepository.hasStoredSpotifySession()
        }
        let profile = try await getLoginUseCase.getUserProfile(userId: userId)
        let firebaseFlag = profile?.hasSpotifyConnection == true
        let hasSession = await musicRepository.hasStoredSpotifySession()
        return firebaseFlag && hasSession
    }

    /// Returns the user's main music player.
    /// Reads UserDefaults first; if nil, falls back to the Firebase user profile and
    /// hydrates UserDefaults + `musicPlayerManager` so subsequent reads are local.
    public func getMainMusicPlayer() async throws -> MusicPlayer? {
        guard let userId = try await swiftDataManager.getCurrentUserId() else {
            return userDefaultsManager.mainMusicPlayer(for: UserDefaultsManager.guestId)
        }

        if let local = userDefaultsManager.mainMusicPlayer(for: userId) {
            await musicPlayerManager.hydrate(for: userId)
            return local
        }

        let profile = try await getLoginUseCase.getUserProfile(userId: userId)
        guard let raw = profile?.mainMusicPlayer,
              let player = MusicPlayer(rawValue: raw) else {
            return nil
        }

        await musicPlayerManager.set(player, for: userId)
        return player
    }
}
