//
//  SearchViewModel.swift
//  Search
//

import Analytics
import Models
import Observation
import SearchUse

/// Search with a debounced query, the albums and artists it found, and the recently
/// opened albums. The query lives here, so the CLI types it like a person would.
@Observable
public final class SearchViewModel: ViewModel {
    public enum Scope: String, Codable, CaseIterable, Sendable { case albums, artists }

    public struct State: Encodable, Equatable {
        public var query = ""
        public var scope = Scope.albums
        public var isSearching = false
        public var albums: [AppleMusicAlbumData] = []
        public var artists: [AppleMusicArtistData] = []
        /// Recently opened albums, newest first; shown while the query is empty.
        public var recents: [AppleMusicAlbumData] = []
    }

    public enum Action {
        case query(String)
        case scope(Scope)
        case openAlbum(id: String, source: AlbumTapSource)
        case openArtist(id: String)
        /// The Clear button: Core asks to confirm before anything is removed.
        case askToClearRecents
    }

    enum Message {
        case viewAction(Action)
        case focused
        case recentsLoaded([AppleMusicAlbumData])
        /// The answer for `query`, or nil when the search failed.
        case results(query: String, MusicSearchResults?)
        case clearConfirmed
    }

    public internal(set) var state = State()
    /// ponytail: the handle of the latest effect (M5), so tests can wait for it.
    @ObservationIgnored var pending: Task<Void, Never>?
    @ObservationIgnored private var searching: Task<Void, Never>?

    private let search: any GetSearchUseCaseProtocol
    private let recents: any GetRecentAlbumsUseCaseProtocol
    private let saveRecent: any SaveRecentAlbumUseCaseProtocol
    private let clearRecents: any ClearRecentAlbumsUseCaseProtocol
    private let analytics: AnalyticsManager
    private let debounce: Duration
    private let openAlbum: (_ id: String) -> Void
    private let openArtist: (_ id: String) -> Void
    private let askToClearRecents: () -> Void

    public init(search: any GetSearchUseCaseProtocol, recents: any GetRecentAlbumsUseCaseProtocol,
                saveRecent: any SaveRecentAlbumUseCaseProtocol, clearRecents: any ClearRecentAlbumsUseCaseProtocol,
                analytics: AnalyticsManager, debounce: Duration = .milliseconds(500),
                openAlbum: @escaping (_ id: String) -> Void, openArtist: @escaping (_ id: String) -> Void,
                askToClearRecents: @escaping () -> Void) {
        self.search = search
        self.recents = recents
        self.saveRecent = saveRecent
        self.clearRecents = clearRecents
        self.analytics = analytics
        self.debounce = debounce
        self.openAlbum = openAlbum
        self.openArtist = openArtist
        self.askToClearRecents = askToClearRecents
    }

    public func send(action: Action) { send(message: .viewAction(action)) }

    /// Search came on screen: its recents load, as the old view's `.task` did on every appear.
    public func focused() { send(message: .focused) }

    /// The clear-recents alert was confirmed. Not an action: only the alert can confirm it.
    public func clearRecentsConfirmed() { send(message: .clearConfirmed) }

    func update(state: inout State, message: Message) {
        switch message {
        case .focused:
            loadRecents()
        case .recentsLoaded(let albums):
            state.recents = albums
        case .viewAction(.query(let query)):
            // SwiftUI may write the same text back; the old view only reacted to a change.
            guard query != state.query else { return }
            state.query = query
            searching?.cancel()
            guard !query.isEmpty else {
                state.albums = []
                state.artists = []
                state.isSearching = false
                return
            }
            state.isSearching = true
            searching = Task { [search, debounce] in
                try? await Task.sleep(for: debounce)
                guard !Task.isCancelled else { return }
                let results = try? await search.search(searchTerm: query)
                // Cancelled while on the wire: a newer query owns the screen, even one with the same text.
                guard !Task.isCancelled else { return }
                send(message: .results(query: query, results))
            }
            pending = searching
        case .results(let query, let results):
            // An answer for a query the user has typed past is stale (M5).
            guard query == state.query else { return }
            state.albums = results?.albums ?? []
            state.artists = results?.artists ?? []
            state.isSearching = false
            if results != nil {
                analytics.log(.search(albumCount: state.albums.count, artistCount: state.artists.count))
            }
        case .viewAction(.scope(let scope)):
            guard scope != state.scope else { return }
            state.scope = scope
            analytics.log(.searchScopeChanged(scope: scope.rawValue))
        case .viewAction(.openAlbum(let id, let source)):
            let list = source == .searchRecent ? state.recents : state.albums
            guard let album = list.first(where: { $0.id == id }) else { return }
            analytics.log(.albumTap(source: source, albumId: id))
            pending = Task { [openAlbum, saveRecent, recents] in
                openAlbum(id)
                await saveRecent.save(album: album)
                send(message: .recentsLoaded(await recents.fetchRecentAlbums()))
            }
        case .viewAction(.openArtist(let id)):
            guard state.artists.contains(where: { $0.id == id }) else { return }
            analytics.log(.artistTap(artistId: id))
            pending = Task { [openArtist] in openArtist(id) }
        case .viewAction(.askToClearRecents):
            // Nothing to clear: no alert, which nothing on screen would draw.
            guard !state.recents.isEmpty else { return }
            pending = Task { [askToClearRecents] in askToClearRecents() }
        case .clearConfirmed:
            analytics.log(.recentClearConfirm)
            state.recents = []
            pending = Task { [clearRecents] in await clearRecents.clearAll() }
        }
    }

    private func loadRecents() {
        pending = Task { [recents] in send(message: .recentsLoaded(await recents.fetchRecentAlbums())) }
    }
}
