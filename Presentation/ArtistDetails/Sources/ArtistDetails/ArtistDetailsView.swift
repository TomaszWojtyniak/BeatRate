//
//  ArtistDetailsView.swift
//  ArtistDetails
//
//  Created by Tomasz Wojtyniak on 17/06/2026.
//

import SwiftUI
import Models
import CoreUI
import Analytics

public struct ArtistDetailsView: View {

    @State private var dataModel: ArtistDetailsDataModel
    private let onOpenAlbum: (AlbumModel) -> Void
    private let onOpenSection: (HomeSection) -> Void

    /// The screen doesn't navigate: Core's stack pushes the album or the section's grid.
    public init(
        albumId: String,
        onOpenAlbum: @escaping (AlbumModel) -> Void,
        onOpenSection: @escaping (HomeSection) -> Void
    ) {
        self._dataModel = State(initialValue: ArtistDetailsDataModel(source: .albumId(albumId)))
        self.onOpenAlbum = onOpenAlbum
        self.onOpenSection = onOpenSection
    }

    public init(
        artistId: String,
        onOpenAlbum: @escaping (AlbumModel) -> Void,
        onOpenSection: @escaping (HomeSection) -> Void
    ) {
        self._dataModel = State(initialValue: ArtistDetailsDataModel(source: .artistId(artistId)))
        self.onOpenAlbum = onOpenAlbum
        self.onOpenSection = onOpenSection
    }

    public var body: some View {
        Group {
            if let artist = dataModel.artist {
                content(artist: artist)
            } else if dataModel.loadFailed {
                failedView
            }
        }
        .loading(
            dataModel.isLoading,
            message: String(localized: .artistLoading)
        )
        .onAppear {
            dataModel.loadIfNeeded()
        }
        .onAppear { dataModel.track(.screenView(.artistDetails)) }
    }
    
    private func content(artist: AppleMusicArtistData) -> some View {
        ScrollView {
            GlassEffectContainer(spacing: Spacing.md) {
                LazyVStack(spacing: Spacing.md) {
                    ArtistHeaderView(artist: artist)
                        .padding(.horizontal, Spacing.md)

                    ForEach(dataModel.sections) { section in
                        HomeSectionView(
                            name: section.sectionName,
                            albums: section.albums,
                            onSelect: { album in
                                dataModel.track(.albumTap(source: .artist, albumId: album.id, section: section.analyticsName))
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
        .softScrollEdges()
    }

    private var failedView: some View {
        ContentUnavailableView {
            Label(String(localized: .artistErrorTitle), systemImage: "exclamationmark.triangle")
        } description: {
            Text(.artistErrorMessage)
        } actions: {
            Button(String(localized: .artistErrorRetry)) {
                dataModel.track(.retryTap(screen: .artistDetails))
                dataModel.loadIfNeeded()
            }
            .buttonStyle(.borderedProminent)
        }
    }
}

#Preview {
    ArtistDetailsView(albumId: "123", onOpenAlbum: { _ in }, onOpenSection: { _ in })
}
