//
//  FavoritesManagerViewModel.swift
//  Account
//

import Analytics
import Foundation
import Models
import Observation
import SearchUse

/// The favorites sheet: a working copy edited here and handed to the account on Save,
/// plus an album search to add from.
@Observable
public final class FavoritesManagerViewModel: ViewModel {
    public struct State: Encodable, Equatable {
        public var working: [AlbumModel]
        public var query = ""
        public var results: [AppleMusicAlbumData] = []
        public var isSearching = false

        public var canAddMore: Bool { working.count < AccountViewModel.maxFavorites }
        public func contains(_ id: String) -> Bool { working.contains { $0.id == id } }
    }

    public enum Action {
        case query(String)
        case add(id: String)
        case remove(at: Int)
        /// SwiftUI's `onMove` offsets: `to` counts the row being moved.
        case move(from: Int, to: Int)
        case save
        case cancel
    }

    enum Message {
        case viewAction(Action)
        case results(term: String, [AppleMusicAlbumData])
    }

    public internal(set) var state: State
    /// ponytail: the handle of the latest effect (M5), so tests can wait for it.
    @ObservationIgnored var pending: Task<Void, Never>?
    @ObservationIgnored private var searching: Task<Void, Never>?

    private let search: any GetSearchUseCaseProtocol
    private let analytics: AnalyticsManager
    private let debounce: Duration
    private let onSave: ([AlbumModel]) -> Void
    private let close: () -> Void

    public init(initial: [AlbumModel], search: any GetSearchUseCaseProtocol, analytics: AnalyticsManager,
                debounce: Duration, onSave: @escaping ([AlbumModel]) -> Void, close: @escaping () -> Void) {
        state = State(working: initial)
        self.search = search
        self.analytics = analytics
        self.debounce = debounce
        self.onSave = onSave
        self.close = close
    }

    public func send(action: Action) { send(message: .viewAction(action)) }

    func update(state: inout State, message: Message) {
        switch message {
        case .viewAction(.query(let query)):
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
        case .results(let term, let albums):
            // An answer for text the user has typed past is stale (M5).
            guard term == Self.term(state.query) else { return }
            state.results = albums
            state.isSearching = false
        case .viewAction(.add(let id)):
            guard state.canAddMore, !state.contains(id), let album = state.results.first(where: { $0.id == id }) else { return }
            analytics.log(.favoriteAdded(albumId: id))
            state.working.append(AlbumModel(id: id, appleMusicAlbumData: album, firebaseAlbumData: nil))
        case .viewAction(.remove(let index)):
            guard state.working.indices.contains(index) else { return }
            analytics.log(.favoriteRemoved)
            state.working.remove(at: index)
        case .viewAction(.move(let from, let to)):
            guard state.working.indices.contains(from), (0...state.working.count).contains(to) else { return }
            let album = state.working.remove(at: from)
            state.working.insert(album, at: to > from ? to - 1 : to)
        case .viewAction(.save):
            analytics.log(.favoritesSaved(count: state.working.count))
            let favorites = state.working
            pending = Task { [onSave, close] in
                onSave(favorites)
                close()
            }
        case .viewAction(.cancel):
            pending = Task { [close] in close() }
        }
    }

    private static func term(_ query: String) -> String { query.trimmingCharacters(in: .whitespaces) }
}
