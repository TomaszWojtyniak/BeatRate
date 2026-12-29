//
//  HomeView.swift
//  HomeUI
//
//  Created by Tomasz Wojtyniak on 23/05/2025.
//

#if !LOGIC_ONLY
import CoreUI
import Home
import Models
import Observation
import SwiftUI

/// The feed Core holds: it reads `state` and sends actions. Loading, refreshing and
/// navigation all live in `HomeViewModel`.
public struct HomeView: View {
    let viewModel: HomeViewModel

    public init(viewModel: HomeViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        content
            .navigationTitle(String(localized: .homeNavigationTitle))
            .toolbarTitleDisplayMode(.inlineLarge)
    }

    @ViewBuilder private func shelf(_ title: LocalizedStringResource, albums: [AlbumModel]) -> some View {
        if !albums.isEmpty {
            HomeSectionView(name: String(localized: title), albums: albums) { viewModel.send(action: .openAlbum(id: $0.id)) }
        }
    }

    @ViewBuilder private var content: some View {
        let state = viewModel.state
        switch state.phase {
        case .idle, .loading:
            ProgressView(String(localized: .homeLoading))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .empty:
            NoticeView(title: .homeEmptyTitle, systemImage: "music.note.list", message: .homeEmptyMessage,
                       button: .homeEmptyRefresh) { viewModel.send(action: .retry) }
        case .failed:
            NoticeView(title: .homeLoadFailedTitle, systemImage: "wifi.exclamationmark", message: .homeLoadFailedMessage,
                       button: .homeLoadFailedRetry) { viewModel.send(action: .retry) }
        case .ready:
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Spacing.xl) {
                    shelf(.homeUnrated, albums: state.unrated)
                    shelf(.homeRated, albums: state.rated)
                    ForEach(state.sections) { section in
                        HomeSectionView(
                            name: section.sectionName,
                            albums: section.albums,
                            onSelect: { viewModel.send(action: .openAlbum(id: $0.id)) },
                            onSeeAll: { viewModel.send(action: .seeAll(section: section.name)) }
                        )
                    }
                }
                .scenePadding(.horizontal)
                .pageTop()
                .padding(.bottom, Spacing.lg)
            }
            // Pull to refresh needs the feed to bounce even when it fits the
            // screen; everywhere else content that fits stays put.
            .scrollBounceBehavior(.always, axes: .vertical)
            .refreshable {
                viewModel.send(action: .refresh)
                // `.refreshable` wants to await: wait for Core, so the spinner stays until the feed is back.
                for await refreshing in Observations({ viewModel.state.isRefreshing }) where !refreshing { break }
            }
        }
    }
}
#endif
