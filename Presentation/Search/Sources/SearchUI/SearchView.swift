//
//  SearchView.swift
//  Search
//
//  Created by Tomasz Wojtyniak on 23/05/2025.
//

#if !LOGIC_ONLY
import SwiftUI
import Models
import CoreUI
import Search

@MainActor
public struct SearchView: View {

    let viewModel: SearchViewModel

    public init(viewModel: SearchViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        let state = viewModel.state
        VStack(spacing: 0) {
            // Only offer the album/artist toggle once a search returns
            // something — it's meaningless over recents or an empty state.
            if !state.albums.isEmpty || !state.artists.isEmpty {
                Picker(String(localized: .searchScopeTitle), selection: Binding(get: { state.scope }, set: { viewModel.send(action: .scope($0)) })) {
                    ForEach(SearchViewModel.Scope.allCases, id: \.self) { option in
                        Text(option.title).tag(option)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, Spacing.md)
                .padding(.top, Spacing.md)
                .padding(.bottom, Spacing.sm)
                .readableContentWidth()
            }

            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .loading(state.isSearching, message: String(localized: .searchSearching))
        }
        .meshBackground()
        .navigationTitle(String(localized: .searchNavigationTitle))
        .toolbarTitleDisplayMode(.inlineLarge)
        .searchable(
            text: Binding(get: { state.query }, set: { viewModel.send(action: .query($0)) }),
            placement: .automatic,
            prompt: state.scope.prompt
        )
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        let state = viewModel.state
        if state.query.isEmpty {
            // Recents are always albums — we don't track recent artists.
            RecentAlbumsSection(
                albums: state.recents,
                onAlbumTap: { viewModel.send(action: .openAlbum(id: $0.id, source: .searchRecent)) },
                onClear: { viewModel.send(action: .askToClearRecents) }
            )
        } else {
            switch state.scope {
            case .albums: albumResults
            case .artists: artistResults
            }
        }
    }

    @ViewBuilder
    private var albumResults: some View {
        if viewModel.state.albums.isEmpty {
            if !viewModel.state.isSearching {
                noResults(for: .albums, icon: "music.note.list")
            }
        } else {
            List(viewModel.state.albums) { album in
                Button {
                    viewModel.send(action: .openAlbum(id: album.id, source: .searchResult))
                } label: {
                    SearchAlbumRow(album: album)
                }
                .buttonStyle(.plain)
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
    }

    @ViewBuilder
    private var artistResults: some View {
        if viewModel.state.artists.isEmpty {
            if !viewModel.state.isSearching {
                noResults(for: .artists, icon: "person.2")
            }
        } else {
            List(viewModel.state.artists) { artist in
                Button {
                    viewModel.send(action: .openArtist(id: artist.id))
                } label: {
                    SearchArtistRow(artist: artist)
                }
                .buttonStyle(.plain)
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
    }

    private func noResults(for what: SearchViewModel.Scope, icon: String) -> some View {
        ContentUnavailableView {
            Label(String(localized: .searchNoResultsTitle), systemImage: icon)
        } description: {
            Text(what.noResultsMessage(for: viewModel.state.query))
        }
    }
}

/// Which catalog type the search bar targets, in words.
private extension SearchViewModel.Scope {
    var title: String {
        switch self {
        case .albums: String(localized: .searchScopeAlbums)
        case .artists: String(localized: .searchScopeArtists)
        }
    }

    var prompt: String {
        switch self {
        case .albums: String(localized: .searchPromptAlbums)
        case .artists: String(localized: .searchPromptArtists)
        }
    }

    func noResultsMessage(for searchText: String) -> String {
        switch self {
        case .albums: String(localized: .searchNoResultsAlbums(query: searchText))
        case .artists: String(localized: .searchNoResultsArtists(query: searchText))
        }
    }
}

#endif
