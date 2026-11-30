//
//  HomeView.swift
//  Home
//
//  Created by Tomasz Wojtyniak on 23/05/2025.
//

import SwiftUI
import Models
import CoreUI
import Analytics

@MainActor
public struct HomeView: View {
    @State private var dataModel: HomeDataModel = HomeDataModel()
    private let onOpenAlbum: (AlbumModel) -> Void
    private let onOpenSection: (HomeSection) -> Void

    /// The screen doesn't navigate: Core's stack pushes what these open.
    public init(onOpenAlbum: @escaping (AlbumModel) -> Void, onOpenSection: @escaping (HomeSection) -> Void) {
        self.onOpenAlbum = onOpenAlbum
        self.onOpenSection = onOpenSection
    }

    public var body: some View {
        // ZStack, not Group: Group hands its modifiers to each branch, so
        // onAppear/.task would re-fire on every loading → ready switch.
        ZStack {
            switch dataModel.state {
            case .loading:
                VStack(spacing: Spacing.sm) {
                    ProgressView()
                        .tint(Color.accentPrimary)
                    Text(.homeLoading)
                        .textStyle(.body, color: .secondaryText)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .meshBackground()

            case .empty:
                ContentUnavailableView {
                    Label(String(localized: .homeEmptyTitle), systemImage: "music.note.list")
                        .foregroundStyle(Color.primaryText)
                } description: {
                    Text(.homeEmptyMessage)
                        .textStyle(.body, color: .secondaryText)
                } actions: {
                    Button(String(localized: .homeEmptyRefresh)) {
                        Task { await dataModel.retry() }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.accentPrimary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .meshBackground()

            case .failed:
                ContentUnavailableView {
                    Label(String(localized: .homeLoadFailedTitle), systemImage: "wifi.exclamationmark")
                        .foregroundStyle(Color.primaryText)
                } description: {
                    Text(.homeLoadFailedMessage)
                        .textStyle(.body, color: .secondaryText)
                } actions: {
                    Button(String(localized: .homeLoadFailedRetry)) {
                        Task { await dataModel.retry() }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.accentPrimary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .meshBackground()

            case .ready:
                ScrollView {
                    GlassEffectContainer(spacing: Spacing.md) {
                        LazyVStack(spacing: Spacing.md) {
                            ForEach(self.dataModel.homeSections) { section in
                                HomeSectionView(
                                    name: section.sectionName,
                                    albums: section.albums,
                                    onSelect: { album in
                                        dataModel.trackHomeAlbumTap(album)
                                        onOpenAlbum(album)
                                    },
                                    onSeeAll: { onOpenSection(section) }
                                )
                                .padding(Spacing.lg)
                                .roundedMaterialBackground()
                                .padding(.horizontal, Spacing.md)
                            }
                        }
                        .padding(.bottom, Spacing.lg)
                    }
                }
                .meshBackground()
                .refreshable {
                    await dataModel.refreshData()
                }
                .softScrollEdges()
            }
        }
        .onAppear { dataModel.track(.screenView(.home)) }
        .navigationTitle(String(localized: .homeNavigationTitle))
        .toolbarTitleDisplayMode(.inlineLarge)
        .task(priority: .userInitiated) {
            // High priority - user is waiting for initial home screen load
            await self.dataModel.loadInitialData()
        }
    }
}

#Preview {
    HomeView(onOpenAlbum: { _ in }, onOpenSection: { _ in })
}
