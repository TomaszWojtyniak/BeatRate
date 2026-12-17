//
//  SectionAlbumsGridView.swift
//  Home
//
//  Created by Tomasz Wojtyniak on 11/06/2026.
//

import SwiftUI
import Models

/// Full-screen, vertically scrolling grid showing every album of a section.
/// Pushed from a section's "See all" button; a tap goes to `onSelect`, which pushes.
public struct SectionAlbumsGridView: View {

    /// As many columns as fit covers of at least `Size.shelfItemMin`: two on any
    /// iPhone in portrait, five or six on iPhone Duo's inner display, so a cover
    /// keeps the size it has in a shelf instead of growing with the window.
    private static let columns = [GridItem(.adaptive(minimum: Size.shelfItemMin), spacing: Spacing.md)]

    let name: String
    let albums: [AlbumModel]
    let onSelect: (AlbumModel) -> Void

    public init(name: String, albums: [AlbumModel], onSelect: @escaping (AlbumModel) -> Void) {
        self.name = name
        self.albums = albums
        self.onSelect = onSelect
    }

    public var body: some View {
        ScrollView {
            LazyVGrid(
                columns: Self.columns,
                spacing: Spacing.lg
            ) {
                ForEach(albums) { album in
                    Button {
                        onSelect(album)
                    } label: {
                        SectionAlbumView(album: album, size: nil)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Spacing.md)
            .padding(.bottom, Spacing.lg)
        }
        .meshBackground()
        .navigationTitle(name)
        .softScrollEdges()
    }
}

#Preview {
    NavigationStack {
        SectionAlbumsGridView(
            name: "New Releases",
            albums: [AlbumModel.albumPlaceholder],
            onSelect: { _ in }
        )
    }
}
