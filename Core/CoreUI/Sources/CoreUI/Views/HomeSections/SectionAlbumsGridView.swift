//
//  SectionAlbumsGridView.swift
//  CoreUI
//
//  Created by Tomasz Wojtyniak on 11/06/2026.
//

import Models
import SwiftUI

/// Every album of a section, pushed from its "See all"; a tap goes to `onSelect`.
public struct SectionAlbumsGridView: View {
    let name: String
    let albums: [AlbumModel]
    let onSelect: (AlbumModel) -> Void
    /// As many columns as fit covers of a shelf's size: two on an iPhone, more in a wide window.
    @ScaledMetric(relativeTo: .subheadline) private var cover = Size.shelfCover

    public init(name: String, albums: [AlbumModel], onSelect: @escaping (AlbumModel) -> Void) {
        self.name = name
        self.albums = albums
        self.onSelect = onSelect
    }

    public var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: min(cover, Size.shelfCoverMax)), spacing: Spacing.md,
                                         alignment: .top)], spacing: Spacing.lg) {
                ForEach(albums) { album in
                    SectionAlbumView(album: album, source: "grid-\(album.id)") { onSelect(album) }
                }
            }
            .scenePadding()
        }
        .navigationTitle(name)
        .toolbarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        SectionAlbumsGridView(name: "New Releases", albums: [.albumPlaceholder], onSelect: { _ in })
    }
}
