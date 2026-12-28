//
//  HomeViewModel.swift
//  Home
//

import AccountUseCases
import Analytics
import CoreApp
import HomeUseCases
import Models
import Observation
import OSLog

/// The feed. It loads on focus (phase 4, decision 1B), not in `init`: the tabs exist before the
/// splash has cached the sections, and a feed behind the no-access screen is never seen.
@Observable
public final class HomeViewModel: ViewModel {
    public struct State: Encodable, Equatable {
        public enum Phase: String, Encodable { case idle, loading, ready, failed, empty }
        public var phase = Phase.idle
        /// Listened to lately and not rated yet: the first shelf.
        public var unrated: [AlbumModel] = []
        /// The user's latest ratings; a guest's are the ones from the onboarding.
        public var rated: [AlbumModel] = []
        public var sections: [HomeSection] = []
        public var isRefreshing = false
    }

    public enum Action {
        case openAlbum(id: String)
        /// "See all" on a section, by its name.
        case seeAll(section: String)
        case refresh
        case retry
    }

    enum Message {
        case viewAction(Action)
        case focused
        case loaded([HomeSection])
        case loadFailed
        case shelvesLoaded(unrated: [AlbumModel]?, rated: [AlbumModel]?)
    }

    public internal(set) var state = State()
    /// ponytail: the handle of the latest effect (M5), so tests can wait for it.
    @ObservationIgnored var pending: Task<Void, Never>?

    private let getHome: any GetHomeUseCaseProtocol
    private let setHome: any SetHomeUseCaseProtocol
    private let getShelves: any GetHomeShelvesUseCaseProtocol
    private let players: MusicPlayerManager
    private let analytics: AnalyticsManager
    private let crashLogger: CrashLogger
    private let openAlbum: (AlbumModel) -> Void
    private let openSection: (HomeSection) -> Void

    public init(getHome: any GetHomeUseCaseProtocol, setHome: any SetHomeUseCaseProtocol,
                getShelves: any GetHomeShelvesUseCaseProtocol, players: MusicPlayerManager, analytics: AnalyticsManager,
                crashLogger: CrashLogger, openAlbum: @escaping (AlbumModel) -> Void,
                openSection: @escaping (HomeSection) -> Void) {
        self.getHome = getHome
        self.setHome = setHome
        self.getShelves = getShelves
        self.players = players
        self.analytics = analytics
        self.crashLogger = crashLogger
        self.openAlbum = openAlbum
        self.openSection = openSection
    }

    public func send(action: Action) { send(message: .viewAction(action)) }

    /// The feed came on screen; the first time, it loads.
    public func focused() { send(message: .focused) }

    func update(state: inout State, message: Message) {
        switch message {
        case .focused:
            // The first time it loads; after that it reloads quietly, as the old view's `.task`
            // did on every appear, so ratings and a sign-in or sign-out show on the chips.
            if state.phase == .idle { state.phase = .loading }
            fetch()
        case .loaded(let sections):
            state.sections = sections
            state.phase = sections.isEmpty ? .empty : .ready
            state.isRefreshing = false
        case .loadFailed:
            // Whatever is already on screen wins: a failed refresh must not blank a feed the
            // user can still read. An empty answer that succeeded is `.empty`, not an outage.
            state.phase = state.sections.isEmpty ? .failed : .ready
            state.isRefreshing = false
        case .shelvesLoaded(let unrated, let rated):
            // Nil is a failed read: what is on screen stays.
            state.unrated = unrated ?? state.unrated
            state.rated = rated ?? state.rated
        case .viewAction(.retry):
            analytics.log(.retryTap(screen: .home))
            state.phase = .loading
            fetch()
        case .viewAction(.refresh):
            analytics.log(.pullToRefresh(screen: .home))
            state.isRefreshing = true
            pending = Task { [setHome] in
                do {
                    try await setHome.clearCache()
                } catch {
                    Logger.home.error("Failed to clear cache: \(error)")   // reloads anyway
                }
                fetch()
            }
        case .viewAction(.openAlbum(let id)):
            let shelves = state.sections.map { ($0.analyticsName, $0.albums) }
                + [("Listened, not rated", state.unrated), ("Your ratings", state.rated)]
            guard let (name, albums) = shelves.first(where: { $0.1.contains { $0.id == id } }),
                  let album = albums.first(where: { $0.id == id }) else { return }
            analytics.log(.albumTap(source: .homeSection, albumId: id, section: name))
            pending = Task { [openAlbum] in openAlbum(album) }
        case .viewAction(.seeAll(let name)):
            guard let section = state.sections.first(where: { $0.name == name }) else { return }
            pending = Task { [openSection] in openSection(section) }
        }
    }

    private func fetch() {
        pending = Task { [getHome, getShelves, players, crashLogger] in
            do {
                send(message: .loaded(try await getHome.fetchHomeSections()))
            } catch {
                CrashLogger.log("Failed to fetch sections: \(error)", to: .home)
                crashLogger.reportToCrashlytics(error: error)
                send(message: .loadFailed)
            }
            let shelves = await getShelves.fetchShelves(for: players.current)
            send(message: .shelvesLoaded(unrated: shelves.unrated, rated: shelves.rated))
        }
    }
}
