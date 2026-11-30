//
//  SearchView.swift
//  Search
//
//  Created by Tomasz Wojtyniak on 23/05/2025.
//

import SwiftUI
import Models
import CoreUI
import Analytics

@MainActor
public struct SearchView: View {

    /// Which catalog type the search bar targets.
    private enum SearchScope: String, CaseIterable, Identifiable {
        case albums
        case artists

        var id: Self { self }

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

    @State private var dataModel = SearchDataModel()
    @State private var searchText: String = ""
    @State private var scope: SearchScope = .albums
    private let onOpenAlbum: (String) -> Void
    private let onOpenArtist: (String) -> Void

    /// The screen doesn't navigate: Core's stack pushes the album or artist by id.
    public init(onOpenAlbum: @escaping (String) -> Void, onOpenArtist: @escaping (String) -> Void) {
        self.onOpenAlbum = onOpenAlbum
        self.onOpenArtist = onOpenArtist
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Only offer the album/artist toggle once a search returns
            // something — it's meaningless over recents or an empty state.
            if dataModel.hasResults {
                Picker(String(localized: .searchScopeTitle), selection: $scope) {
                    ForEach(SearchScope.allCases) { option in
                        Text(option.title).tag(option)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, Spacing.md)
                .padding(.top, Spacing.md)
                .padding(.bottom, Spacing.sm)
            }

            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .loading(dataModel.isLoading, message: String(localized: .searchSearching))
        }
        .meshBackground()
        .navigationTitle(String(localized: .searchNavigationTitle))
        .toolbarTitleDisplayMode(.inlineLarge)
        .searchable(
            text: $searchText,
            placement: .automatic,
            prompt: scope.prompt
        )
        .onChange(of: searchText) {
            dataModel.searchAlbum(searchTerm: searchText)
        }
        .onChange(of: scope) { _, scope in
            dataModel.track(.searchScopeChanged(scope: scope.rawValue))
        }
        .task {
            await dataModel.loadRecentAlbums()
        }
        .onAppear { dataModel.track(.screenView(.search)) }
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        if searchText.isEmpty {
            // Recents are always albums — we don't track recent artists.
            RecentAlbumsSection(
                albums: dataModel.recentAlbums,
                onAlbumTap: { handleAlbumTap($0, source: .searchRecent) },
                onClear: { dataModel.clearRecentAlbums() }
            )
        } else {
            switch scope {
            case .albums: albumResults
            case .artists: artistResults
            }
        }
    }

    @ViewBuilder
    private var albumResults: some View {
        if dataModel.albums.isEmpty {
            if !dataModel.isLoading {
                noResults(for: .albums, icon: "music.note.list")
            }
        } else {
            List(dataModel.albums) { album in
                Button {
                    handleAlbumTap(album, source: .searchResult)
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
        if dataModel.artists.isEmpty {
            if !dataModel.isLoading {
                noResults(for: .artists, icon: "person.2")
            }
        } else {
            List(dataModel.artists) { artist in
                Button {
                    handleArtistTap(artist)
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

    private func noResults(for what: SearchScope, icon: String) -> some View {
        ContentUnavailableView {
            Label(String(localized: .searchNoResultsTitle), systemImage: icon)
        } description: {
            Text(what.noResultsMessage(for: searchText))
        }
    }

    // MARK: - Actions

    private func handleAlbumTap(_ album: AppleMusicAlbumData, source: AlbumTapSource) {
        dataModel.albumTapped(album, source: source)
        onOpenAlbum(album.id)
    }

    private func handleArtistTap(_ artist: AppleMusicArtistData) {
        dataModel.artistTapped(artist)
        onOpenArtist(artist.id)
    }
}

#Preview {
    NavigationStack {
        SearchView(onOpenAlbum: { _ in }, onOpenArtist: { _ in })
    }
}
