//
//  FavoritesManagerModel.swift
//  Account
//
//  Created by Claude on 22/07/2026.
//

import Foundation
import Observation
import Composition
import Models
import SearchUse
import Analytics

/// Backs the favorites manager sheet. Holds a *working copy* of the favorites so
/// edits can be committed on Done or discarded on Cancel, plus debounced album
/// search reused from `GetSearchUseCase`.
@MainActor
@Observable
public final class FavoritesManagerModel {
    private let getSearchUseCase: GetSearchUseCaseProtocol
    private let analyticsManager: AnalyticsManager
    private(set) var searchTask: Task<Void, Never>?
    private let debounce: Duration

    public var working: [AlbumModel]
    public var searchText: String = ""
    public var results: [AppleMusicAlbumData] = []
    public var isSearching: Bool = false

    public var canAddMore: Bool { working.count < AccountViewModel.maxFavorites }

    public init(initial: [AlbumModel],
         getSearchUseCase: GetSearchUseCaseProtocol = Graph.current.getSearch,
         analyticsManager: AnalyticsManager = Graph.current.analytics,
         debounce: Duration = .milliseconds(500)) {
        self.debounce = debounce
        self.working = initial
        self.getSearchUseCase = getSearchUseCase
        self.analyticsManager = analyticsManager
    }

    public func track(_ event: AnalyticsEvent) {
        analyticsManager.log(event)
    }

    public func contains(_ id: String) -> Bool {
        working.contains { $0.id == id }
    }

    public func add(_ data: AppleMusicAlbumData) {
        guard canAddMore, !contains(data.id) else { return }
        analyticsManager.log(.favoriteAdded(albumId: data.id))
        working.append(AlbumModel(id: data.id, appleMusicAlbumData: data, firebaseAlbumData: nil))
    }

    public func remove(atOffsets offsets: IndexSet) {
        analyticsManager.log(.favoriteRemoved)
        for index in offsets.reversed() { working.remove(at: index) }
    }

    public func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        // SwiftUI's `move(fromOffsets:toOffset:)` without SwiftUI: the logic builds headless.
        let moving = source.map { working[$0] }
        var rest = working.indices.filter { !source.contains($0) }.map { working[$0] }
        rest.insert(contentsOf: moving, at: destination - source.count(in: 0..<destination))
        working = rest
    }

    /// Debounced search (500ms) mirroring `SearchDataModel`. Empty text clears
    /// results so the sheet falls back to the favorites editor.
    public func search() {
        searchTask?.cancel()

        let term = searchText.trimmingCharacters(in: .whitespaces)
        guard !term.isEmpty else {
            results = []
            isSearching = false
            return
        }

        isSearching = true
        searchTask = Task {
            try? await Task.sleep(for: debounce)
            guard !Task.isCancelled else { isSearching = false; return }

            do {
                let found = try await getSearchUseCase.search(searchTerm: term)
                guard !Task.isCancelled else { isSearching = false; return }
                results = found.albums
            } catch {
                guard !Task.isCancelled else { isSearching = false; return }
                results = []
            }
            isSearching = false
        }
    }
}
