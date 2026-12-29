import Analytics
import CoreApp
import Foundation
import Models
import SettingUseCases
import SplashUseCases
import SpotifyService
@testable import Settings

struct StubError: Error {}

/// Records every analytics call instead of sending it to Firebase.
@MainActor
final class StubAnalyticsBackend: AnalyticsBackend {
    private(set) var events: [(name: String, parameters: [String: Any]?)] = []

    func logEvent(_ name: String, parameters: [String: Any]?) {
        events.append((name, parameters))
    }

    func setConsent(analyticsGranted: Bool) {}
    func setCollectionEnabled(_ enabled: Bool) {}
    func resetData() {}
    func setUserProperty(_ value: String?, forName name: String) {}
    func setUserID(_ userId: String?) {}

    /// Whether `event` was logged with exactly its name and parameters.
    func logged(_ event: AnalyticsEvent) -> Bool {
        let expected = event.parameters as NSDictionary
        return events.contains { $0.name == event.name && (($0.parameters ?? [:]) as NSDictionary) == expected }
    }
}

/// An opted-in analytics manager over its own defaults suite, recording into a stub.
@MainActor
func makeAnalytics() -> (AnalyticsManager, StubAnalyticsBackend) {
    let backend = StubAnalyticsBackend()
    let manager = AnalyticsManager(defaults: UserDefaults(suiteName: "Analytics.\(UUID())")!, backend: backend)
    manager.setAnalyticsEnabled(true)
    return (manager, backend)
}

/// Main-actor because the protocol inherits its package's default main-actor isolation.
@MainActor
final class StubSplashUseCase: GetSplashUseCaseProtocol {
    var cachedSections: [HomeSection] = []
    var sections: Result<[HomeSection], StubError> = .success([])
    var musicKitAuthorized = true
    var authorizationDetermined = true
    var playerHydrated = true
    var spotifyConnection = SpotifyConnectionState.connected(premium: .premium)
    var cacheValid = false
    var loggedIn = false
    var credentialsValid = true
    var failsToLogOut = false
    private(set) var logoutCount = 0
    private(set) var cachedSectionWrites: [[HomeSection]] = []
    private(set) var refreshedPremium: [SpotifyPremiumStatus] = []
    private(set) var musicKitAuthorizationRequests = 0

    func getCachedSections() async throws -> [HomeSection] { cachedSections }
    func fetchHomeSections() async throws -> [HomeSection] { try sections.get() }

    func authorizeMusicKit() async -> Bool {
        musicKitAuthorizationRequests += 1
        return musicKitAuthorized
    }

    func isMusicKitAuthorizationDetermined() async -> Bool { authorizationDetermined }
    func adoptGuestData() async {}
    func hydrateMainMusicPlayer() async -> Bool { playerHydrated }
    func verifySpotifyConnection() async -> SpotifyConnectionState { spotifyConnection }
    func refreshSpotifyPremium(_ premium: SpotifyPremiumStatus) async { refreshedPremium.append(premium) }
    func cacheSections(_ sections: [HomeSection]) async throws { cachedSectionWrites.append(sections) }
    func isCacheValid() async -> Bool { cacheValid }
    func isUserLoggedIn() async -> Bool { loggedIn }
    func areCredentialsValid() async -> Bool { credentialsValid }

    func logout() async throws {
        logoutCount += 1
        if failsToLogOut { throw StubError() }
    }

    func getCurrentNonce() async -> String { "nonce" }
    var failsToDeleteAccount = false
    private(set) var deletedCredentials: [String] = []

    func deleteAccount(credential: AppleSignInCredential) async throws {
        if failsToDeleteAccount { throw StubError() }
        deletedCredentials.append(credential.user)
    }
}

/// Main-actor because the protocol inherits its package's default main-actor isolation.
@MainActor
final class StubSettingsUseCase: GetSettingsUseCaseProtocol {
    var spotifyStatus: Result<Bool, StubError> = .success(false)
    private(set) var statusLoads = 0

    func loadSpotifyStatus() async throws -> Bool {
        statusLoads += 1
        return try spotifyStatus.get()
    }
    func loadAppleMusicStatus() async throws -> Bool { false }
    func getMainMusicPlayer() async throws -> MusicPlayer? { nil }
}

/// What a settings screen asked its host for, in order.
final class SettingsRequests {
    var sheets: [AppSheet] = []
    var alerts: [AppAlert] = []
    var closes = 0
    var deletions = 0
}

/// A view model whose latest effect is `pending`.
@MainActor protocol Settling: AnyObject {
    var pending: Task<Void, Never>? { get }
}

extension Settling {
    /// Waits for the effects in flight, including ones they start in turn.
    func settled() async {
        var awaited: Task<Void, Never>?
        while let effect = pending, effect != awaited {
            awaited = effect
            await effect.value
        }
    }
}

extension SettingsViewModel: Settling {}
extension DeleteAccountViewModel: Settling {}
