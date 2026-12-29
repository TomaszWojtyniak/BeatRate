import Analytics
import AppUseCases
import AuthenticationServices
import Composition
import CoreApp
import FirebaseService
import HomeUseCases
import ArtistUseCase
import SearchUse
import LoginUseCases
import SettingUseCases
import AccountUseCases
import Foundation
import Models
import MusicKitService
import Security
import Splash
import SplashUseCases
import SpotifyService
import SwiftDataManager
import Synchronization
@testable import AppRoot

struct StubError: Error {}

func temporaryDefaults() -> UserDefaults {
    UserDefaults(suiteName: FileManager.default.temporaryDirectory.appending(path: "AppRootTests.\(UUID())").path)!
}

/// Records analytics calls instead of sending them.
final class StubAnalyticsBackend: AnalyticsBackend {
    private(set) var events: [String] = []
    private(set) var userIDs: [String?] = []
    /// `screen_view` events by their parameters, in order.
    private(set) var screenViews: [[String: String]] = []
    var screens: [String] { screenViews.compactMap { $0["screen_name"] } }

    func logEvent(_ name: String, parameters: [String: Any]?) {
        events.append(name)
        if name == "screen_view" { screenViews.append(parameters as? [String: String] ?? [:]) }
    }
    func setUserID(_ userId: String?) { userIDs.append(userId) }
    func setConsent(analyticsGranted: Bool) {}
    func setCollectionEnabled(_ enabled: Bool) {}
    func resetData() {}
    func setUserProperty(_ value: String?, forName name: String) {}
}

/// Records the user identifiers crash reports are tagged with.
nonisolated final class StubCrashBackend: CrashBackend {
    private let ids = Mutex<[String?]>([])
    var userIDs: [String?] { ids.withLock { $0 } }

    func setUserID(_ userId: String?) { ids.withLock { $0.append(userId) } }
    func setCollectionEnabled(_ enabled: Bool) {}
    func record(_ error: Error) {}
    func log(_ message: String) {}
    func setCustomValue(_ value: String, forKey key: String) {}
}

/// The login state as the store reports it; `login` and `logout` push to the one stream.
final class StubAppUseCase: GetAppUseCaseProtocol {
    var isLoggedIn = false
    var user: User?
    var failsToLoadUser = false
    var musicAccess = true
    private(set) var musicAccessChecks = 0
    private let stream: AsyncStream<Bool>
    private let continuation: AsyncStream<Bool>.Continuation

    init() {
        (stream, continuation) = AsyncStream.makeStream(of: Bool.self)
    }

    func getCurrentUser() async throws -> User? {
        if failsToLoadUser { throw StubError() }
        return user
    }
    func isUserLoggedIn() async -> Bool { isLoggedIn }
    func observeLoginState() -> AsyncStream<Bool> { stream }
    func hasMusicAccess() async -> Bool {
        musicAccessChecks += 1
        return musicAccess
    }
    func push(_ isLoggedIn: Bool) { continuation.yield(isLoggedIn) }
}

/// A splash that never gets past its first step, so a test finishes it by hand. Logging out
/// and deleting the account sign the session out on purpose, as the real use case does.
final class StalledSplash: GetSplashUseCaseProtocol {
    private let session: SessionManager
    private(set) var logouts = 0
    private(set) var deletions = 0
    /// Off to see what a deletion closes by itself, without the session change clearing every sheet.
    var deletionSignsOut = true

    init(session: SessionManager) {
        self.session = session
    }

    func isUserLoggedIn() async -> Bool {
        try? await Task.sleep(for: .seconds(3600))
        return false
    }
    func getCachedSections() async throws -> [HomeSection] { [] }
    func fetchHomeSections() async throws -> [HomeSection] { [] }
    func authorizeMusicKit() async -> Bool { true }
    func isMusicKitAuthorizationDetermined() async -> Bool { true }
    func adoptGuestData() async {}
    func hydrateMainMusicPlayer() async -> Bool { true }
    func verifySpotifyConnection() async -> SpotifyConnectionState { .notConnected }
    func refreshSpotifyPremium(_ premium: SpotifyPremiumStatus) async {}
    func cacheSections(_ sections: [HomeSection]) async throws {}
    func isCacheValid() async -> Bool { false }
    func areCredentialsValid() async -> Bool { true }
    func logout() async throws {
        logouts += 1
        signOut()
    }
    func getCurrentNonce() async -> String { "" }
    func deleteAccount(credential: AppleSignInCredential) async throws {
        deletions += 1
        if deletionSignsOut { signOut() }
    }

    private func signOut() {
        session.userDidLogout()
        session.update(isLoggedIn: false)
    }
}

/// Everything an `AppNavigator` talks to, as doubles, and the splashes it has made.
final class Harness {
    let app = StubAppUseCase()
    let home = StubHomeUseCases()
    let albums = StubAlbumUseCases()
    let artists = StubArtistUseCase()
    let search = StubSearchUseCases()
    let login = StubLoginUseCases()
    lazy var settings = StubSettingsUseCases(players: players)
    let account = StubAccountUseCases()
    let session = SessionManager()
    lazy var splash = StalledSplash(session: session)
    let userDefaults = UserDefaultsManager(defaults: temporaryDefaults())
    lazy var players = MusicPlayerManager(userDefaultsManager: userDefaults)
    let shelves = StubShelvesUseCases()
    let backend = StubAnalyticsBackend()
    let crash = StubCrashBackend()
    let analytics: AnalyticsManager
    private(set) var splashes: [SplashViewModel] = []
    /// What the tab screens asked to sign in for; a navigator replaces this with its own.
    private(set) var loginRequests: [LoginPromptReason] = []
    private var finishers: [() -> Void] = []
    private var onboardingStarters: [(() -> Void)?] = []
    /// Whether the latest splash may hand over to the onboarding.
    var splashOffersOnboarding: Bool { (onboardingStarters.last ?? nil) != nil }

    init(consent: Bool? = nil) {
        analytics = AnalyticsManager(defaults: temporaryDefaults(), backend: backend)
        if let consent { analytics.setConsent(consent) }
    }

    func navigator() -> AppNavigator {
        AppNavigator(getApp: app, session: session, players: players, screens: screens, analytics: analytics,
                     crashLogger: CrashLogger(backend: crash), userDefaults: userDefaults) { onNeedsOnboarding, onFinish in
            let splash = SplashViewModel(getSplash: self.splash, players: self.players, analytics: self.analytics,
                                         retryDelay: .zero, onFinish: onFinish)
            self.splashes.append(splash)
            self.finishers.append(onFinish)
            self.onboardingStarters.append(onNeedsOnboarding)
            return splash
        }
    }

    func tabNavigator() -> TabNavigator {
        TabNavigator(getApp: app, session: session, screens: screens, analytics: analytics)
    }

    var screens: Screens {
        Screens(getHome: home, setHome: home, details: albums, albumById: albums, getArtist: artists, search: search, recents: search,
                saveRecent: search, clearRecents: search, searchDebounce: .zero, getLogin: login, setLogin: login,
                getSettings: settings, setSettings: settings, getSplash: splash,
                getAccount: account, setAccount: account,
                getHomeShelves: shelves, onboarding: shelves, session: session, players: players,
                analytics: analytics, crashLogger: CrashLogger(backend: crash)) { [weak self] in self?.loginRequests.append($0) }
    }

    /// Ends the latest splash the way it ends itself.
    func finishSplash() { finishers.last?() }

    /// The latest splash found a guest on a first launch.
    func startOnboarding() { (onboardingStarters.last ?? nil)?() }
}

/// Waits up to a second for `condition`, for effects that run on their own tasks.
func eventually(_ condition: () -> Bool) async {
    for _ in 0..<200 where !condition() {
        try? await Task.sleep(for: .milliseconds(5))
    }
}

extension Edges {
    /// Every edge stubbed: nobody signed in, nothing stored, nothing reachable.
    static func stub() -> Edges {
        Edges(
            database: EmptyDatabase(),
            firebaseAuth: SignedOutAuth(),
            musicKit: DeniedMusicKit(),
            spotifyTransport: OfflineTransport(),
            spotifyPresenter: { nil },
            keychain: EmptyKeychain(),
            appleIDCredentialState: { _ in .notFound },
            defaults: temporaryDefaults(),
            modelContainer: SwiftDataManager.inMemoryContainer(),
            analytics: StubAnalyticsBackend(),
            crash: StubCrashBackend(),
            retryDelay: .zero
        )
    }
}

struct EmptyDatabase: RealtimeDatabase {
    func read(_ path: String) async throws -> DatabaseValue { DatabaseValue(nil) }
    func write(_ value: DatabaseValue, to path: String) async throws {}
    func update(_ path: String, with values: [String: DatabaseValue]) async throws {}
    func serverTimestamp() -> DatabaseValue { DatabaseValue(nil) }
}

struct SignedOutAuth: FirebaseAuthProviding {
    func currentUserId() async -> String? { nil }
    func signIn(idToken: String, rawNonce: String, fullName: PersonNameComponents?) async throws -> FirebaseSignIn { throw StubError() }
    func signOut() async throws {}
    func reauthenticate(idToken: String, rawNonce: String, fullName: PersonNameComponents?) async throws { throw StubError() }
    func revokeToken(authorizationCode: String) async throws {}
    func deleteCurrentUser() async throws { throw StubError() }
}

struct DeniedMusicKit: MusicKitServiceProtocol {
    func requestMusicAuthorization() async -> MusicAuthorizationResult {
        await MusicAuthorizationResult(status: .denied, hasSubscription: false)
    }
    func isAuthorized() async -> Bool { false }
    func isAuthorizationDetermined() async -> Bool { true }
    func fetchAlbumData(by id: String) async throws -> AppleMusicAlbumData? { nil }
    func fetchArtistData(byId artistId: String) async throws -> AppleMusicArtistData? { nil }
    func fetchArtistData(forAlbumId albumId: String) async throws -> AppleMusicArtistData? { nil }
    func searchAlbums(searchTerm: String) async throws -> [AppleMusicAlbumData] { [] }
    func search(searchTerm: String) async throws -> MusicSearchResults { throw StubError() }
    func fetchRecentlyPlayedAlbums() async throws -> [AppleMusicAlbumData] { [] }
}

struct OfflineTransport: SpotifyTransport {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) { throw StubError() }
}

struct EmptyKeychain: KeychainBackend {
    func update(_ query: [String: Any], attributes: [String: Any]) -> OSStatus { errSecItemNotFound }
    func add(_ attributes: [String: Any]) -> OSStatus { errSecSuccess }
    func copyMatching(_ query: [String: Any]) -> (OSStatus, AnyObject?) { (errSecItemNotFound, nil) }
    func delete(_ query: [String: Any]) -> OSStatus { errSecSuccess }
}

extension StackNavigator {
    /// Waits for the running effect and every effect it starts, until none is left.
    func settled() async {
        var awaited: Task<Void, Never>?
        while let effect = pending, effect != awaited {
            awaited = effect
            await effect.value
        }
    }
}

extension TabNavigator {
    /// Waits for the running effect and every effect it starts, until none is left.
    func settled() async {
        var awaited: Task<Void, Never>?
        while let effect = pending, effect != awaited {
            awaited = effect
            await effect.value
        }
    }
}

/// The feed: one section holding album "1", the album the control journeys open.
final class StubHomeUseCases: GetHomeUseCaseProtocol, SetHomeUseCaseProtocol {
    static let album = StubAlbumUseCases.album("1")
    var sections = [HomeSection(name: "New Releases", analyticsName: "New Releases", albums: [album])]
    private(set) var fetchCount = 0

    func fetchHomeSections() async throws -> [HomeSection] {
        fetchCount += 1
        return sections
    }

    func clearCache() async throws {}
}

/// Every album exists, nobody has rated it, and every save succeeds.
final class StubAlbumUseCases: GetAlbumDetailsUseCaseProtocol, GetAlbumByIdUseCaseProtocol {
    func getUserRating(albumId: String) async throws -> Double? { nil }
    func saveAlbumRating(albumId: String, rating: Double, albumMetadata: (artist: String, title: String)?) async throws {}
    func getUpdatedAlbum(albumId: String) async throws -> AlbumModel? { nil }
    func fetchFullAlbum(albumId: String) async throws -> AlbumModel { Self.album(albumId) }
    func fetchAlbum(id albumId: String) async throws -> AlbumModel { Self.album(albumId) }

    static func album(_ id: String) -> AlbumModel {
        AlbumModel(id: id, appleMusicAlbumData: AppleMusicAlbumData(
            id: id, title: "T", artist: "A", coverUrl: nil, releaseDate: nil, genre: nil,
            appleMusicUrl: URL(string: "https://music.apple.com/album/\(id)")), firebaseAlbumData: nil)
    }
}

/// Every artist has one album, "1".
final class StubArtistUseCase: GetArtistDetailsUseCaseProtocol {
    func fetchArtist(byId artistId: String) async throws -> AppleMusicArtistData { Self.artist }
    func fetchArtist(forAlbumId albumId: String) async throws -> AppleMusicArtistData { Self.artist }

    static let artist = AppleMusicArtistData(id: "ar", name: "Artist", imageUrl: nil, genres: [], appleMusicUrl: nil,
                                             albums: [StubAlbumUseCases.album("1").appleMusicAlbumData])
}

/// Every query finds album "9" and artist "ar"; recents live in memory.
final class StubSearchUseCases: GetSearchUseCaseProtocol, GetRecentAlbumsUseCaseProtocol, SaveRecentAlbumUseCaseProtocol,
                                ClearRecentAlbumsUseCaseProtocol {
    var recents: [AppleMusicAlbumData] = []

    func search(searchTerm: String) async throws -> MusicSearchResults {
        MusicSearchResults(albums: [StubAlbumUseCases.album("9").appleMusicAlbumData], artists: [StubArtistUseCase.artist])
    }
    func fetchRecentAlbums() async -> [AppleMusicAlbumData] { recents }
    func save(album: AppleMusicAlbumData) async { recents.insert(album, at: 0) }
    func clearAll() async { recents = [] }
}

/// Signing in always works and signs in as "u1".
final class StubLoginUseCases: GetLoginUseCaseProtocol, SetLoginUseCaseProtocol {
    func getCurrentNonce() async -> String { "nonce" }
    func getUserProfile(userId: String) async throws -> FirebaseUserProfile? { nil }
    func performCompleteLogin(credential: AppleSignInCredential) async throws -> String { "u1" }
    func saveUserProfile(userId: String, profile: FirebaseUserProfile) async throws {}
}

/// Every player connects, and saving one makes it the current player of "u1".
final class StubSettingsUseCases: GetSettingsUseCaseProtocol, SetSettingsUseCaseProtocol {
    private let players: MusicPlayerManager

    init(players: MusicPlayerManager) {
        self.players = players
    }

    func connectAppleMusic() async throws -> AppleMusicAccess { .granted }
    func connectSpotify() async throws -> Bool { true }
    func setMainMusicPlayer(_ player: MusicPlayer) async throws { players.set(player, for: "u1") }
    func loadAppleMusicStatus() async throws -> Bool { true }
    func loadSpotifyStatus() async throws -> Bool { false }
    func getMainMusicPlayer() async throws -> MusicPlayer? { players.current }
}

extension Route {
    /// The screen this route logs, for comparing roots in tests.
    var screenName: String? { screenView.parameters["screen_name"] as? String }
}

/// A signed-in "u1" with no ratings, favorites or history.
final class StubAccountUseCases: GetAccountUseCaseProtocol, SetAccountUseCaseProtocol {
    var rated: [AlbumModel] = []
    private(set) var sectionLoads = 0
    private(set) var ratedLoads = 0
    private(set) var recentsLoads = 0

    func getCurrentUserId() async throws -> String? { "u1" }
    func getUserRatedAlbums() async throws -> [AlbumModel] {
        ratedLoads += 1
        return rated
    }
    func getRecentlyListenedAlbums(for player: MusicPlayer) async throws -> [AlbumModel] {
        recentsLoads += 1
        return []
    }
    func getAlbumSections(recentlyListenedFor player: MusicPlayer?) async throws -> (rated: [AlbumModel]?, recentlyListened: [AlbumModel]?) {
        sectionLoads += 1
        return (rated, [])
    }
    var favorites: [AlbumModel] = []
    private(set) var savedFavoriteIds: [[String]] = []

    func getFavoriteAlbums() async throws -> [AlbumModel] { favorites }
    func setFavoriteAlbums(albumIds: [String]) async throws { savedFavoriteIds.append(albumIds) }
}

/// Nothing listened to and nothing known; keeps the ratings it is given.
final class StubShelvesUseCases: GetHomeShelvesUseCaseProtocol, OnboardingUseCaseProtocol {
    var known: [AlbumModel] = []
    private(set) var savedRatings: [GuestRating] = []

    func fetchShelves(for player: MusicPlayer?) async -> (unrated: [AlbumModel]?, rated: [AlbumModel]?) { ([], []) }
    func recentlyListened(on player: MusicPlayer) async throws -> [AlbumModel] { [] }
    func knownAlbums() async -> AsyncStream<AlbumModel> {
        AsyncStream { continuation in
            known.forEach { continuation.yield($0) }
            continuation.finish()
        }
    }
    func ratedByListeners(albumId: String) async -> AlbumModel? { nil }
    func saveRatings(_ ratings: [GuestRating]) async { savedRatings = ratings }
}
