//
//  HomeSectionView.swift
//  Home
//
//  Created by Tomasz Wojtyniak on 26/06/2025.
//

import SwiftUI
import Models

public struct HomeSectionView: View {

    static let seeAllThreshold = 10

    let name: String
    let albums: [AlbumModel]
    let onSelect: (AlbumModel) -> Void
    let onSeeAll: (() -> Void)?

    public init(name: String, albums: [AlbumModel], onSelect: @escaping (AlbumModel) -> Void, onSeeAll: (() -> Void)? = nil) {
        self.name = name
        self.albums = albums
        self.onSelect = onSelect
        self.onSeeAll = onSeeAll
    }

    private var visibleAlbums: [AlbumModel] {
        Self.visibleAlbums(albums, canSeeAll: onSeeAll != nil)
    }

    /// With a "See all" destination the row is capped; without one it shows everything.
    static func visibleAlbums(_ albums: [AlbumModel], canSeeAll: Bool) -> [AlbumModel] {
        canSeeAll ? Array(albums.prefix(seeAllThreshold)) : albums
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(alignment: .firstTextBaseline) {
                Text(name)
                    .textStyle(.titleSection)

                Spacer()

                if albums.count > Self.seeAllThreshold, let onSeeAll {
                    Button(action: onSeeAll) {
                        Text(.homeSectionSeeAll)
                            .textStyle(.captionEmphasis, color: .accentPrimary)
                    }
                    .buttonStyle(.plain)
                }
            }

            ScrollView(.horizontal) {
                LazyHStack(spacing: Spacing.sm) {
                    ForEach(visibleAlbums) { album in
                        Button {
                            onSelect(album)
                        } label: {
                            SectionAlbumView(album: album)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }
}

#Preview {
    HomeSectionView(name: "New Releases", albums: [AlbumModel.albumPlaceholder], onSelect: { _ in })
}
