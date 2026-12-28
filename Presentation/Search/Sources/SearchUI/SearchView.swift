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
import Analytics
import Search

/// The search Core holds: recents while the field is empty, else the results of its scope.
public struct SearchView: View {
    let viewModel: SearchViewModel
    /// The confirmation is Core state: the view model asks for it, this view draws it.
    @Environment(\.presenter) private var presenter

    public init(viewModel: SearchViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        let state = viewModel.state
        List {
            if state.query.isEmpty {
                // Recents are always albums — we don't track recent artists.
                if !state.recents.isEmpty {
                    Section {
                        ForEach(state.recents) { albumRow($0, source: .searchRecent) }
                    } header: {
                        recentsHeader
                    }
                }
            } else {
                switch state.scope {
                case .albums: ForEach(state.albums) { albumRow($0, source: .searchResult) }
                case .artists: ForEach(state.artists) { artistRow($0) }
                }
            }
        }
        .listStyle(.plain)
        .overlay { notice }
        // Not `.searchScopes`: iOS 27 doesn't show them for a search tab.
        .safeAreaBar(edge: .top) {
            // Only once a search returns something: it means nothing over recents or no results.
            if !state.albums.isEmpty || !state.artists.isEmpty { scopePicker }
        }
        .navigationTitle(String(localized: .searchNavigationTitle))
        .toolbarTitleDisplayMode(.inlineLarge)
        .searchable(text: Binding(get: { state.query }, set: { viewModel.send(action: .query($0)) }),
                    prompt: state.scope.prompt)
        .alert(String(localized: .searchRecentClearTitle), isPresented: presenter.binding(.clearRecents)) {
            Button(String(localized: .searchRecentCancel), role: .cancel) { presenter.answerAlert(false) }
            Button(String(localized: .searchRecentClear), role: .destructive) { presenter.answerAlert(true) }
        } message: {
            Text(.searchRecentClearMessage)
        }
    }

    private var scopePicker: some View {
        Picker(String(localized: .searchScopeTitle),
               selection: Binding(get: { viewModel.state.scope }, set: { viewModel.send(action: .scope($0)) })) {
            ForEach(SearchViewModel.Scope.allCases, id: \.self) { Text($0.title).tag($0) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .readableContentWidth()
        .scenePadding(.horizontal)
        .padding(.vertical, Spacing.xs)
    }

    private var recentsHeader: some View {
        HStack {
            Text(.searchRecentTitle)
                .textStyle(.section)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button(String(localized: .searchRecentClear)) { viewModel.send(action: .askToClearRecents) }
                .frame(minHeight: Size.touchTarget)
        }
        .textCase(nil)
    }

    private func albumRow(_ album: AppleMusicAlbumData, source: AlbumTapSource) -> some View {
        Button {
            viewModel.send(action: .openAlbum(id: album.id, source: source))
        } label: {
            AlbumRow(album: album, showsGenre: true)
        }
        .buttonStyle(.plain)
    }

    private func artistRow(_ artist: AppleMusicArtistData) -> some View {
        Button {
            viewModel.send(action: .openArtist(id: artist.id))
        } label: {
            HStack(spacing: Spacing.sm) {
                AlbumCoverImage(url: artist.imageUrl, placeholderIconStyle: .icon)
                    .frame(width: Size.rowCover, height: Size.rowCover)
                    .clipShape(.circle)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(artist.name).textStyle(.headline)
                    if !artist.genres.isEmpty {
                        Text(artist.genres.joined(separator: ", ")).textStyle(.detail)
                    }
                }
                .lineLimit(2)
                Spacer(minLength: 0)
            }
            .contentShape(.rect)
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(.plain)
    }

    /// What stands in for an empty list.
    @ViewBuilder private var notice: some View {
        let state = viewModel.state
        if state.query.isEmpty {
            if state.recents.isEmpty {
                ContentUnavailableView(String(localized: .searchRecentEmptyTitle), systemImage: "magnifyingglass",
                                       description: Text(.searchRecentEmptyMessage))
            }
        } else if state.scope == .albums ? state.albums.isEmpty : state.artists.isEmpty {
            if state.isSearching {
                ProgressView(String(localized: .searchSearching))
            } else {
                ContentUnavailableView(String(localized: .searchNoResultsTitle),
                                       systemImage: state.scope == .albums ? "music.note.list" : "person.2",
                                       description: Text(state.scope.noResultsMessage(for: state.query)))
            }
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
