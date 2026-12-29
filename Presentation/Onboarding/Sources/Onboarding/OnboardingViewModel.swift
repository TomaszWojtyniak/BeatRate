//
//  OnboardingViewModel.swift
//  Onboarding
//

import AccountUseCases
import AlbumDetails
import Analytics
import CoreApp
import Foundation
import Login
import Models
import Observation
import SearchUse
import SettingUseCases

/// The first launch, step by step: where the user listens, access to music, albums they
/// listened to lately, their first ratings, and only then an account to keep them.
/// Ratings wait on the device until the user signs in.
@Observable
public final class OnboardingViewModel: ViewModel {
    /// How many albums can be rated here: enough to feel it, few enough to finish.
    public static let maxAlbums = 3
    static let maxRecents = 12

    public struct State: Encodable, Equatable {
        public enum Step: String, Encodable { case welcome, player, access, albums, rate, save }
        public enum Failure: Encodable, Equatable {
            case spotify
            /// `offersSettings`: refused earlier, so only Settings can grant it now.
            case musicAccess(offersSettings: Bool)
        }

        public var step = Step.welcome
        public var player: MusicPlayer?
        public var isConnecting = false
        public var failure: Failure?

        /// Until the user's own albums are here, or have taken too long.
        public var isLoadingHistory = false
        public var isLoadingKnown = false
        /// Listened to lately, newest first.
        public var recent: [AlbumModel] = []
        public var known: [AlbumModel] = []
        /// Picked from the search, so they stay on the page once it closes.
        public var found: [AlbumModel] = []
        public var query = ""
        public var results: [AppleMusicAlbumData] = []
        public var isSearching = false
        /// In the order they were picked, which is the order they are rated in.
        public var selected: [AlbumModel] = []

        public var rateIndex = 0
        public var ratings: [String: Double] = [:]

        /// Nothing to pick from yet.
        public var isLoadingAlbums: Bool { isLoadingHistory || (isLoadingKnown && recent.isEmpty && known.isEmpty) }
        public var canPickMore: Bool { selected.count < OnboardingViewModel.maxAlbums }
        public func isSelected(_ id: String) -> Bool { selected.contains { $0.id == id } }
        /// The album being rated.
        public var current: AlbumModel? {
            step == .rate && selected.indices.contains(rateIndex) ? selected[rateIndex] : nil
        }
        public var isLastAlbum: Bool { rateIndex == selected.count - 1 }
        /// The albums that got a rating, each carrying it.
        public var rated: [AlbumModel] {
            selected.compactMap { album in
                ratings[album.id].map {
                    AlbumModel(id: album.id, appleMusicAlbumData: album.appleMusicAlbumData,
                               firebaseAlbumData: album.firebaseAlbumData, userRating: $0)
                }
            }
        }
    }

    public enum Action {
        case start
        /// "I already have an account".
        case signIn
        case back
        case choosePlayer(MusicPlayer)
        /// Connects the player and asks for music access; also the retry after a failure.
        case connect
        case continueWithoutHistory
        case continueWithoutMusic
        /// The view opens the URL itself.
        case openSettings
        case toggleAlbum(id: String)
        case query(String)
        case rateAlbums
        case skipAlbums
        /// The final value for the current album; 0 takes it back.
        case rate(Double)
        case next
        case skipAlbum
    }

    enum Message {
        case viewAction(Action)
        case connected(hasHistory: Bool)
        case connectFailed(State.Failure)
        case recentLoaded([AlbumModel])
        /// The history takes too long: go on without it. It still shows if it comes.
        case historyOverdue
        case knownLoaded(AlbumModel)
        case knownFinished
        case results(term: String, [AppleMusicAlbumData])
        case listenersLoaded(AlbumModel)
        case ratingsSaved
    }

    public internal(set) var state = State()
    /// The sign-in of the last step, once it shows.
    public private(set) var login: LoginPromptViewModel?
    /// ponytail: the handle of the latest effect (M5), so tests can wait for it.
    @ObservationIgnored var pending: Task<Void, Never>?
    @ObservationIgnored private var loading: Task<Void, Never>?
    @ObservationIgnored private var patience: Task<Void, Never>?
    @ObservationIgnored private var searching: Task<Void, Never>?

    private let getSettings: any GetSettingsUseCaseProtocol
    private let setSettings: any SetSettingsUseCaseProtocol
    private let onboarding: any OnboardingUseCaseProtocol
    private let search: any GetSearchUseCaseProtocol
    private let analytics: AnalyticsManager
    private let debounce: Duration
    private let historyPatience: Duration
    private let requestLogin: () -> Void
    private let makeLogin: (_ onDismiss: @escaping () -> Void) -> LoginPromptViewModel
    private let onFinish: () -> Void

    public init(getSettings: any GetSettingsUseCaseProtocol, setSettings: any SetSettingsUseCaseProtocol,
                onboarding: any OnboardingUseCaseProtocol, search: any GetSearchUseCaseProtocol,
                analytics: AnalyticsManager, debounce: Duration, historyPatience: Duration = .seconds(5), requestLogin: @escaping () -> Void,
                makeLogin: @escaping (_ onDismiss: @escaping () -> Void) -> LoginPromptViewModel,
                onFinish: @escaping () -> Void) {
        self.getSettings = getSettings
        self.setSettings = setSettings
        self.onboarding = onboarding
        self.search = search
        self.analytics = analytics
        self.debounce = debounce
        self.historyPatience = historyPatience
        self.requestLogin = requestLogin
        self.makeLogin = makeLogin
        self.onFinish = onFinish
        logStep(.welcome)
    }

    public func send(action: Action) { send(message: .viewAction(action)) }

    func update(state: inout State, message: Message) {
        let step = state.step
        switch message {
        case .viewAction(let action):
            update(state: &state, action: action)
        case .connected(let hasHistory):
            state.isConnecting = false
            state.step = .albums
            state.isLoadingHistory = hasHistory
            state.isLoadingKnown = true
            loadAlbums(from: hasHistory ? state.player : nil)
        case .connectFailed(let failure):
            state.isConnecting = false
            state.failure = failure
        case .recentLoaded(let albums):
            state.recent = Array(albums.prefix(Self.maxRecents))
            state.known.removeAll { known in state.recent.contains { $0.id == known.id } }
            state.isLoadingHistory = false
            patience?.cancel()
        case .historyOverdue:
            state.isLoadingHistory = false
        case .knownLoaded(let album):
            guard !(state.recent + state.known).contains(where: { $0.id == album.id }) else { return }
            state.known.append(album)
        case .knownFinished:
            state.isLoadingKnown = false
        case .results(let term, let albums):
            // An answer for text the user has typed past is stale (M5).
            guard term == Self.term(state.query) else { return }
            state.results = albums
            state.isSearching = false
        case .listenersLoaded(let album):
            guard let index = state.selected.firstIndex(where: { $0.id == album.id }) else { return }
            state.selected[index] = album
        case .ratingsSaved:
            state.step = .save
            login = makeLogin { [weak self] in self?.onFinish() }
        }
        if state.step != step { logStep(state.step) }
    }

    private func update(state: inout State, action: Action) {
        switch (state.step, action) {
        case (.welcome, .start):
            state.step = .player
        case (.welcome, .signIn):
            pending = Task { [requestLogin] in requestLogin() }
        case (.player, .choosePlayer(let player)):
            analytics.log(.musicPlayerSelected(player: player.rawValue, mode: "onboarding"))
            state.player = player
            state.step = .access
        case (_, .back):
            goBack(&state)
        case (.access, .connect):
            analytics.log(.permissionContinueTap)
            connect(&state, withHistory: true)
        case (.access, .continueWithoutHistory):
            guard state.failure == .spotify else { return }
            connect(&state, withHistory: false)
        case (.access, .continueWithoutMusic):
            // Never a dead end: the tabs explain what is missing (App Review 5.1.1).
            guard case .musicAccess = state.failure else { return }
            finish()
        case (.access, .openSettings):
            analytics.log(.openSystemSettingsTap)
        case (.albums, .toggleAlbum(let id)):
            toggle(id, &state)
        case (.albums, .query(let query)):
            searchAlbums(query, &state)
        case (.albums, .rateAlbums):
            guard !state.selected.isEmpty else { return }
            state.rateIndex = 0
            state.step = .rate
            loadListeners(of: state.selected)
        case (.albums, .skipAlbums):
            finish()
        case (.rate, .rate(let rating)):
            guard RatingScale.isValid(rating), let album = state.current else { return }
            state.ratings[album.id] = rating > 0 ? rating : nil
        case (.rate, .next):
            guard let album = state.current, let rating = state.ratings[album.id] else { return }
            analytics.log(.rateAlbum(albumId: album.id, rating: rating))
            advance(&state)
        case (.rate, .skipAlbum):
            guard let album = state.current else { return }
            state.ratings[album.id] = nil
            advance(&state)
        default:
            // An action of a step that is not on screen.
            return
        }
    }

    private func goBack(_ state: inout State) {
        switch state.step {
        case .player:
            state.step = .welcome
        case .access:
            guard !state.isConnecting else { return }
            state.failure = nil
            state.step = .player
        case .albums:
            loading?.cancel()
            patience?.cancel()
            searching?.cancel()
            let player = state.player
            state = State(step: .player, player: player)
        case .rate:
            if state.rateIndex > 0 { state.rateIndex -= 1 } else { state.step = .albums }
        case .welcome, .save:
            return
        }
    }

    // MARK: - Player and access

    private func connect(_ state: inout State, withHistory: Bool) {
        guard !state.isConnecting, let player = state.player else { return }
        state.isConnecting = true
        state.failure = nil
        pending = Task {
            if player == .spotify, withHistory, await !connectSpotify() {
                send(message: .connectFailed(.spotify))
                return
            }
            // Spotify too: the covers and tracks come from the Apple Music catalog.
            switch await connectAppleMusic() {
            case .granted: break
            case .refused:
                send(message: .connectFailed(.musicAccess(offersSettings: false)))
                return
            case .denied:
                send(message: .connectFailed(.musicAccess(offersSettings: true)))
                return
            }
            // A player is saved only once it connected (parity 20).
            if withHistory {
                do {
                    try await setSettings.setMainMusicPlayer(player)
                } catch {
                    CrashLogger.log("Failed to set main music player: \(error)", to: .onboarding)
                }
            }
            send(message: .connected(hasHistory: withHistory))
        }
    }

    private func connectSpotify() async -> Bool {
        if (try? await getSettings.loadSpotifyStatus()) == true { return true }
        do {
            return try await setSettings.connectSpotify()
        } catch {
            CrashLogger.report("Connect.spotify", "onboarding connect failed: \(error)", to: .onboarding)
            return false
        }
    }

    private func connectAppleMusic() async -> AppleMusicAccess {
        do {
            return try await setSettings.connectAppleMusic()
        } catch {
            CrashLogger.report("Connect.appleMusic", "onboarding connect failed: \(error)", to: .onboarding)
            return .refused
        }
    }

    // MARK: - Albums

    /// The history and the known albums load side by side, so neither can hold the other up.
    private func loadAlbums(from player: MusicPlayer?) {
        loading?.cancel()
        patience?.cancel()
        if player != nil {
            patience = Task { [historyPatience] in
                try? await Task.sleep(for: historyPatience)
                guard !Task.isCancelled else { return }
                send(message: .historyOverdue)
            }
        }
        loading = Task { [onboarding] in
            async let history: Void = loadHistory(from: player)
            for await album in await onboarding.knownAlbums() {
                guard !Task.isCancelled else { return }
                send(message: .knownLoaded(album))
            }
            guard !Task.isCancelled else { return }
            send(message: .knownFinished)
            await history
        }
        pending = loading
    }

    private func loadHistory(from player: MusicPlayer?) async {
        guard let player else { return }
        // A history that cannot be read is no reason to stop: the known albums are there.
        let albums = (try? await onboarding.recentlyListened(on: player)) ?? []
        guard !Task.isCancelled else { return }
        send(message: .recentLoaded(albums))
    }

    private func toggle(_ id: String, _ state: inout State) {
        if let index = state.selected.firstIndex(where: { $0.id == id }) {
            state.selected.remove(at: index)
            state.ratings[id] = nil
            return
        }
        guard state.canPickMore else { return }
        if let album = (state.found + state.recent + state.known).first(where: { $0.id == id }) {
            state.selected.append(album)
        } else if let data = state.results.first(where: { $0.id == id }) {
            let album = AlbumModel(id: id, appleMusicAlbumData: data, firebaseAlbumData: nil)
            state.found.append(album)
            state.selected.append(album)
        }
    }

    private func searchAlbums(_ query: String, _ state: inout State) {
        state.query = query
        searching?.cancel()
        let term = Self.term(query)
        guard !term.isEmpty else {
            state.results = []
            state.isSearching = false
            return
        }
        state.isSearching = true
        searching = Task { [search, debounce] in
            try? await Task.sleep(for: debounce)
            guard !Task.isCancelled else { return }
            let albums = (try? await search.search(searchTerm: term))?.albums ?? []
            guard !Task.isCancelled else { return }
            send(message: .results(term: term, albums))
        }
        pending = searching
    }

    private static func term(_ query: String) -> String { query.trimmingCharacters(in: .whitespaces) }

    // MARK: - Ratings

    /// Albums from the history and the search come without the listeners' average.
    private func loadListeners(of albums: [AlbumModel]) {
        let missing = albums.filter { $0.firebaseAlbumData == nil }
        guard !missing.isEmpty else { return }
        pending = Task { [onboarding] in
            for album in missing {
                if let loaded = await onboarding.ratedByListeners(albumId: album.id) { send(message: .listenersLoaded(loaded)) }
            }
        }
    }

    private func advance(_ state: inout State) {
        guard state.isLastAlbum else {
            state.rateIndex += 1
            return
        }
        // Newest first, as an account lists them.
        let ratings = state.rated.reversed().compactMap { album in
            album.userRating.map { GuestRating(album: album.appleMusicAlbumData, rating: $0) }
        }
        guard !ratings.isEmpty else {
            finish()
            return
        }
        pending = Task { [onboarding] in
            await onboarding.saveRatings(ratings)
            send(message: .ratingsSaved)
        }
    }

    private func finish() {
        pending = Task { [onFinish] in onFinish() }
    }

    private func logStep(_ step: State.Step) {
        analytics.log(.screenView(.onboarding, ["step": step.rawValue]))
    }
}
