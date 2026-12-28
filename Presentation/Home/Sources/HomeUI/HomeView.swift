//
//  HomeView.swift
//  HomeUI
//
//  Created by Tomasz Wojtyniak on 23/05/2025.
//

#if !LOGIC_ONLY
import CoreUI
import Home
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
        let state = viewModel.state
        ZStack {
            switch state.phase {
            case .idle, .loading:
                VStack(spacing: Spacing.sm) {
                    ProgressView()
                        .tint(Color.accentPrimary)
                    Text(.homeLoading)
                        .textStyle(.body, color: .secondaryText)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .meshBackground()

            case .empty:
                unavailable(title: .homeEmptyTitle, systemImage: "music.note.list",
                            message: .homeEmptyMessage, button: .homeEmptyRefresh)

            case .failed:
                unavailable(title: .homeLoadFailedTitle, systemImage: "wifi.exclamationmark",
                            message: .homeLoadFailedMessage, button: .homeLoadFailedRetry)

            case .ready:
                ScrollView {
                    GlassEffectContainer(spacing: Spacing.md) {
                        LazyVStack(spacing: Spacing.md) {
                            ForEach(state.sections) { section in
                                HomeSectionView(
                                    name: section.sectionName,
                                    albums: section.albums,
                                    onSelect: { viewModel.send(action: .openAlbum(id: $0.id)) },
                                    onSeeAll: { viewModel.send(action: .seeAll(section: section.name)) }
                                )
                                .sectionChrome()
                            }
                        }
                        .padding(.bottom, Spacing.lg)
                    }
                }
                .meshBackground()
                // Pull to refresh needs the feed to bounce even when it fits the
                // screen; everywhere else content that fits stays put.
                .scrollBounceBehavior(.always, axes: .vertical)
                .refreshable {
                    viewModel.send(action: .refresh)
                    // `.refreshable` wants to await: wait for Core, so the spinner stays until the feed is back.
                    for await refreshing in Observations({ viewModel.state.isRefreshing }) where !refreshing { break }
                }
                .softScrollEdges()
            }
        }
        .navigationTitle(String(localized: .homeNavigationTitle))
        .toolbarTitleDisplayMode(.inlineLarge)
    }

    private func unavailable(title: LocalizedStringResource, systemImage: String, message: LocalizedStringResource,
                             button: LocalizedStringResource) -> some View {
        ContentUnavailableView {
            Label(String(localized: title), systemImage: systemImage)
                .foregroundStyle(Color.primaryText)
        } description: {
            Text(message)
                .textStyle(.body, color: .secondaryText)
        } actions: {
            Button {
                viewModel.send(action: .retry)
            } label: {
                Text(String(localized: button))
                    .foregroundStyle(Color.onAccentPrimary)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.accentPrimary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .meshBackground()
    }
}
#endif
