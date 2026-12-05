//
//  AccountViewModel.swift
//  Account
//

import AccountUseCases
import Analytics
import CoreApp
import Foundation
import LoginUseCases
import Models
import Observation
import OSLog

/// The signed-in account: profile, favorites, recently listened and rated albums. It loads
/// on its first focus and refreshes only the ratings when it comes back (parity 15).
@Observable
public final class AccountViewModel: ViewModel {
    public static let maxFavorites = 4
    public static let minRatingsForAverage = 5

    public struct State: Encodable, Equatable {
        public enum Phase: String, Encodable { case loading, ready }
        public var phase = Phase.loading
        /// Loaded once; until then the favorites section is hidden and a focus loads again.
        public var hasLoaded = false
        public var isRefreshing = false
        public var profile: FirebaseUserProfile?
        public var favorites: [AlbumModel] = []
        public var recentlyListened: [AlbumModel] = []
        public var rated: [AlbumModel] = []

        public var averageRating: Double? { AccountViewModel.average(of: rated.compactMap(\.userRating)) }
        public var canShareFavorites: Bool { favorites.count == AccountViewModel.maxFavorites }

        public func albums(of kind: AccountSection.Kind) -> [AlbumModel] {
            switch kind {
            case .favorites: favorites
            case .recentlyListened: recentlyListened
            case .ratings: rated
            }
        }
    }

    public enum Action {
        case refresh
        case openAlbum(id: String, section: AccountSection.Kind)
        case seeAll(AccountSection.Kind)
        case manageFavorites(source: String)
        case editProfile
        case shareFavorites
        case openSettings
    }

    struct Loaded {
        let profile: FirebaseUserProfile?
        let favorites: [AlbumModel]
        /// nil when that fetch failed: what is shown stays.
        let rated: [AlbumModel]?
        let recentlyListened: [AlbumModel]?
    }

    enum Message {
        case viewAction(Action)
        case focused
        case loaded(Loaded?)
        case ratedRefreshed([AlbumModel]?)
        case playerChanged(MusicPlayer?)
        case recentlyListenedLoaded([AlbumModel])
        case saveFavorites([AlbumModel])
        case favoritesResynced([AlbumModel]?)
        case saveProfile(firstName: String, lastName: String)
        case profileSaved(FirebaseUserProfile)
    }

    public internal(set) var state = State()
    /// ponytail: the handle of the latest effect (M5), so tests can wait for it.
    @ObservationIgnored var pending: Task<Void, Never>?

    private let getAccount: any GetAccountUseCaseProtocol
    private let setAccount: any SetAccountUseCaseProtocol
    private let getLogin: any GetLoginUseCaseProtocol
    private let setLogin: any SetLoginUseCaseProtocol
    private let players: MusicPlayerManager
    private let analytics: AnalyticsManager
    private let openAlbum: (AlbumModel) -> Void
    private let openSection: (AccountSection) -> Void
    private let present: (AppSheet) -> Void

    public init(getAccount: any GetAccountUseCaseProtocol, setAccount: any SetAccountUseCaseProtocol,
                getLogin: any GetLoginUseCaseProtocol, setLogin: any SetLoginUseCaseProtocol, players: MusicPlayerManager,
                analytics: AnalyticsManager, openAlbum: @escaping (AlbumModel) -> Void,
                openSection: @escaping (AccountSection) -> Void, present: @escaping (AppSheet) -> Void) {
        self.getAccount = getAccount
        self.setAccount = setAccount
        self.getLogin = getLogin
        self.setLogin = setLogin
        self.players = players
        self.analytics = analytics
        self.openAlbum = openAlbum
        self.openSection = openSection
        self.present = present
    }

    public func send(action: Action) { send(message: .viewAction(action)) }

    /// The account came on screen: the first time it loads everything, after that the ratings.
    public func focused() { send(message: .focused) }

    /// The main player changed (Settings): the recently listened follow it (parity 16).
    public func playerChanged(_ player: MusicPlayer?) { send(message: .playerChanged(player)) }

    /// Optimistic, at most four; a failed save resyncs from the server (parity 13).
    public func saveFavorites(_ albums: [AlbumModel]) { send(message: .saveFavorites(albums)) }

    /// Returns once the profile is stored (or failed): the edit sheet stays until then.
    public func saveProfile(firstName: String, lastName: String) async {
        send(message: .saveProfile(firstName: firstName, lastName: lastName))
        await pending?.value
    }

    func update(state: inout State, message: Message) {
        switch message {
        case .focused where state.hasLoaded:
            pending = Task { [getAccount] in
                // Leaving the screen cancels nothing here, but a failure keeps the cached ratings.
                send(message: .ratedRefreshed(try? await getAccount.getUserRatedAlbums()))
            }
        case .focused:
            fetchAll()
        case .viewAction(.refresh):
            analytics.log(.pullToRefresh(screen: .account))
            state.isRefreshing = true
            fetchAll()
        case .loaded(let loaded):
            // Everything lands at once (parity 14): a redraw mid-flight used to cancel the refresh.
            state.phase = .ready
            state.isRefreshing = false
            guard let loaded else { return }
            state.profile = loaded.profile
            state.favorites = loaded.favorites
            if let rated = loaded.rated { state.rated = rated }
            if let recentlyListened = loaded.recentlyListened { state.recentlyListened = recentlyListened }
            state.hasLoaded = true
        case .ratedRefreshed(let rated):
            if let rated { state.rated = rated }
        case .playerChanged where !state.hasLoaded:
            // Not visited yet: the first load reads the current player itself.
            return
        case .playerChanged(let player):
            let recentsPlayer = Self.recentsPlayer(player, profile: state.profile)
            pending = Task { [getAccount] in
                guard let recentsPlayer else {
                    CrashLogger.log("Recently listened skipped: \(player == nil ? "no player selected" : "spotify without premium")")
                    send(message: .recentlyListenedLoaded([]))
                    return
                }
                // A failure reads like no history: the section stays hidden.
                let albums = (try? await getAccount.getRecentlyListenedAlbums(for: recentsPlayer)) ?? []
                send(message: .recentlyListenedLoaded(albums))
            }
        case .recentlyListenedLoaded(let albums):
            state.recentlyListened = albums
        case .viewAction(.openAlbum(let id, let kind)):
            guard let album = state.albums(of: kind).first(where: { $0.id == id }) else { return }
            analytics.log(kind == .favorites
                ? .albumTap(source: .favorites, albumId: id)
                : .albumTap(source: .accountSection, albumId: id, section: kind.analyticsName))
            pending = Task { [openAlbum] in openAlbum(album) }
        case .viewAction(.seeAll(let kind)):
            let albums = state.albums(of: kind)
            guard !albums.isEmpty else { return }
            pending = Task { [openSection] in openSection(AccountSection(kind: kind, albums: albums)) }
        case .viewAction(.manageFavorites) where !state.hasLoaded:
            // Not loaded: a manager started from no favorites would overwrite the server's.
            return
        case .viewAction(.manageFavorites(let source)):
            analytics.log(.favoritesManageTap(source: source))
            open(.favoritesManager)
        case .viewAction(.editProfile):
            open(.editProfile)
        case .viewAction(.shareFavorites):
            guard state.canShareFavorites else { return }
            open(.favoritesShare)
        case .viewAction(.openSettings):
            open(.settings)
        case .saveFavorites(let albums):
            let capped = Array(albums.prefix(Self.maxFavorites))
            state.favorites = capped
            pending = Task { [getAccount, setAccount] in
                do {
                    try await setAccount.setFavoriteAlbums(albumIds: capped.map(\.id))
                    Logger.account.info("Saved \(capped.count) favorites")
                } catch {
                    CrashLogger.report("SaveFavorites", "Failed to save favorites: \(error)", to: .account)
                    // Re-sync with the server so the screen cannot drift from what was stored.
                    send(message: .favoritesResynced(try? await getAccount.getFavoriteAlbums()))
                }
            }
        case .favoritesResynced(let albums):
            if let albums { state.favorites = albums }
        case .saveProfile(let firstName, let lastName):
            analytics.log(.editProfileSave)
            let current = state.profile
            pending = Task { [getAccount, setLogin] in
                do {
                    guard let userId = try await getAccount.getCurrentUserId() else {
                        CrashLogger.report("SaveProfile", "No user ID found", to: .account)
                        return
                    }
                    let first = firstName.isEmpty ? nil : firstName
                    let last = lastName.isEmpty ? nil : lastName
                    // Names only: Settings changes the player and Spotify flags without telling this
                    // screen, and the merge leaves nil fields untouched.
                    try await setLogin.saveUserProfile(userId: userId, profile: FirebaseUserProfile(
                        email: current?.email, firstName: first, lastName: last))
                    send(message: .profileSaved(FirebaseUserProfile(
                        email: current?.email, firstName: first, lastName: last,
                        hasAppleMusicSubscription: current?.hasAppleMusicSubscription,
                        hasSpotifyConnection: current?.hasSpotifyConnection,
                        hasSpotifyPremium: current?.hasSpotifyPremium, mainMusicPlayer: current?.mainMusicPlayer)))
                } catch {
                    CrashLogger.report("SaveProfile", "Failed to save user profile: \(error)", to: .account)
                }
            }
        case .profileSaved(let profile):
            state.profile = profile
        }
    }

    private func open(_ sheet: AppSheet) {
        pending = Task { [present] in present(sheet) }
    }

    private func fetchAll() {
        let player = players.current
        pending = Task { [getAccount, getLogin] in
            do {
                guard let userId = try await getAccount.getCurrentUserId() else {
                    Logger.account.error("No user ID found")
                    send(message: .loaded(nil))
                    return
                }
                async let favorites = getAccount.getFavoriteAlbums()
                // The profile first: which player's recents to fetch depends on its Spotify premium flag.
                let profile = try await getLogin.getUserProfile(userId: userId)
                let sections = try await getAccount.getAlbumSections(
                    recentlyListenedFor: Self.recentsPlayer(player, profile: profile))
                send(message: .loaded(Loaded(profile: profile, favorites: try await favorites, rated: sections.rated,
                                             recentlyListened: sections.recentlyListened)))
            } catch {
                Logger.account.error("Failed to load user data: \(error)")
                send(message: .loaded(nil))
            }
        }
    }

    /// Spotify's recently played needs Premium (parity 17).
    nonisolated static func recentsPlayer(_ player: MusicPlayer?, profile: FirebaseUserProfile?) -> MusicPlayer? {
        guard let player, player != .spotify || profile?.hasSpotifyPremium == true else { return nil }
        return player
    }

    /// From five ratings on; 0 means "not rated", as in the album average (parity 12).
    public static func average(of ratings: [Double]) -> Double? {
        let ratings = ratings.filter { $0 > 0 }
        guard ratings.count >= minRatingsForAverage else { return nil }
        return ratings.reduce(0, +) / Double(ratings.count)
    }

    public static func fullName(of profile: FirebaseUserProfile?) -> String? {
        guard let first = profile?.firstName, let last = profile?.lastName else { return nil }
        return "\(first) \(last)".trimmingCharacters(in: .whitespaces)
    }

    public static func displayName(of profile: FirebaseUserProfile?) -> String {
        fullName(of: profile) ?? profile?.email ?? ""
    }

    public static func initials(of profile: FirebaseUserProfile?) -> String {
        let first = (profile?.firstName?.first).map { String($0) } ?? ""
        let last = (profile?.lastName?.first).map { String($0) } ?? ""
        let combined = (first + last).uppercased()
        if !combined.isEmpty { return combined }
        return profile?.email?.first.map { String($0).uppercased() } ?? "?"
    }
}
