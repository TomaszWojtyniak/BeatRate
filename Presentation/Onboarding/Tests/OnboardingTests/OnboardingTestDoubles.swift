import AccountUseCases
import Analytics
import CoreApp
import FirebaseService
import Foundation
import Login
import LoginUseCases
import Models
import SearchUse
import SettingUseCases
@testable import Onboarding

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

/// One stub for both settings use cases. Main-actor because the protocols
/// inherit their package's default main-actor isolation.
@MainActor
final class StubSettingsUseCases: GetSettingsUseCaseProtocol, SetSettingsUseCaseProtocol {
    var appleMusicConnect: Result<AppleMusicAccess, StubError> = .success(.granted)
    var spotifyConnect: Result<Bool, StubError> = .success(true)
    var spotifyAlreadyConnected = false
    var spotifyStatusFails = false
    var failsToSavePlayer = false
    private(set) var spotifyConnectCount = 0
    private(set) var savedPlayers: [MusicPlayer] = []

    func connectAppleMusic() async throws -> AppleMusicAccess { try appleMusicConnect.get() }

    func connectSpotify() async throws -> Bool {
        spotifyConnectCount += 1
        return try spotifyConnect.get()
    }

    func setMainMusicPlayer(_ player: MusicPlayer) async throws {
        if failsToSavePlayer { throw StubError() }
        savedPlayers.append(player)
    }

    func loadSpotifyStatus() async throws -> Bool {
        if spotifyStatusFails { throw StubError() }
        return spotifyAlreadyConnected
    }
    func loadAppleMusicStatus() async throws -> Bool { false }
    func getMainMusicPlayer() async throws -> MusicPlayer? { nil }
}

/// How many times the picker said a player was chosen.
final class Chosen {
    var count = 0
}

extension MusicPlayerPickerViewModel {
    /// Waits for the effects in flight, including ones they start in turn.
    func settled() async {
        var awaited: Task<Void, Never>?
        while let effect = pending, effect != awaited {
            awaited = effect
            await effect.value
        }
    }
}

@MainActor
final class StubOnboardingUseCase: OnboardingUseCaseProtocol {
    var recent: Result<[AlbumModel], StubError> = .success([])
    /// The history never answers, until the caller gives up.
    var historyHangs = false
    var known: [AlbumModel] = []
    /// What the listeners say, by album.
    var listeners: [String: AlbumModel] = [:]
    private(set) var historyPlayers: [MusicPlayer] = []
    private(set) var listenerLoads: [String] = []
    private(set) var savedRatings: [[GuestRating]] = []

    func recentlyListened(on player: MusicPlayer) async throws -> [AlbumModel] {
        historyPlayers.append(player)
        if historyHangs { try await Task.sleep(for: .seconds(60)) }
        return try recent.get()
    }
    func knownAlbums() async -> AsyncStream<AlbumModel> {
        AsyncStream { continuation in
            known.forEach { continuation.yield($0) }
            continuation.finish()
        }
    }
    func ratedByListeners(albumId: String) async -> AlbumModel? {
        listenerLoads.append(albumId)
        return listeners[albumId]
    }
    func saveRatings(_ ratings: [GuestRating]) async { savedRatings.append(ratings) }
}

/// Finds the same albums for every term.
@MainActor
final class StubSearchUseCase: GetSearchUseCaseProtocol {
    var albums: [AppleMusicAlbumData] = []
    private(set) var terms: [String] = []

    func search(searchTerm: String) async throws -> MusicSearchResults {
        terms.append(searchTerm)
        return MusicSearchResults(albums: albums, artists: [])
    }
}

@MainActor
final class StubLoginUseCases: GetLoginUseCaseProtocol, SetLoginUseCaseProtocol {
    func getCurrentNonce() async -> String { "nonce" }
    func getUserProfile(userId: String) async throws -> FirebaseUserProfile? { nil }
    func performCompleteLogin(credential: AppleSignInCredential) async throws -> String { "u1" }
    func saveUserProfile(userId: String, profile: FirebaseUserProfile) async throws {}
}

extension OnboardingViewModel {
    /// Waits for the effects in flight, including ones they start in turn.
    func settled() async {
        var awaited: Task<Void, Never>?
        while let effect = pending, effect != awaited {
            awaited = effect
            await effect.value
        }
    }
}
