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

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var shelfWidth: CGFloat = 0

    private var canSeeAll: Bool { albums.count > Self.seeAllThreshold && onSeeAll != nil }

    public var body: some View {
        if horizontalSizeClass == .regular {
            shelf
        } else {
            card
        }
    }

    /// Compact width: the row inside its card (`.sectionChrome()` draws the card).
    private var card: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(alignment: .firstTextBaseline) {
                Text(name)
                    .textStyle(.titleSection)

                Spacer()

                if canSeeAll, let onSeeAll {
                    Button(action: onSeeAll) {
                        Text(.homeSectionSeeAll)
                            .textStyle(.captionEmphasis, color: .accentPrimaryText)
                    }
                    .buttonStyle(.plain)
                }
            }

            ScrollView(.horizontal) {
                row(size: Size.thumbnailLarge)
            }
            .scrollIndicators(.hidden)
        }
    }

    /// Regular width: a shelf as Apple Music draws one, without a card. The title
    /// leads to "See all", and the covers fill whole columns of the window with the
    /// next one peeking in at the edge. The covers run on to the screen's edge, under
    /// a vertical tab bar too (iPhone Duo opened wide), as Apple Music's shelves do,
    /// rather than stopping short at the safe area.
    private var shelf: some View {
        let layout = ShelfLayout.fitting(width: shelfWidth)
        return VStack(alignment: .leading, spacing: Spacing.sm) {
            Group {
                if canSeeAll, let onSeeAll {
                    Button(action: onSeeAll) {
                        HStack(spacing: Spacing.xxs) {
                            Text(name)
                                .textStyle(.titleSection)
                            Image(systemName: "chevron.right")
                                .textStyle(.iconRowAccessory, color: .secondaryText)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(String(localized: .homeSectionSeeAll))
                } else {
                    Text(name)
                        .textStyle(.titleSection)
                }
            }
            .padding(.horizontal, Spacing.lg)

            ScrollView(.horizontal) {
                row(size: layout.itemWidth)
            }
            .contentMargins(.horizontal, Spacing.lg, for: .scrollContent)
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { shelfWidth = $0 }
    }

    private func row(size: CGFloat) -> some View {
        LazyHStack(spacing: Spacing.sm) {
            ForEach(visibleAlbums) { album in
                Button {
                    onSelect(album)
                } label: {
                    SectionAlbumView(album: album, size: size)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

public extension View {
    /// The chrome around a `HomeSectionView` in a page of sections: a card on a
    /// compact width, nothing on a regular one, where the section is a full-width
    /// shelf.
    func sectionChrome() -> some View {
        modifier(SectionChrome())
    }
}

private struct SectionChrome: ViewModifier {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    func body(content: Content) -> some View {
        if horizontalSizeClass == .regular {
            content
                .padding(.vertical, Spacing.xs)
        } else {
            content
                .padding(Spacing.lg)
                .roundedMaterialBackground()
                .padding(.horizontal, Spacing.md)
        }
    }
}

#Preview {
    HomeSectionView(name: "New Releases", albums: [AlbumModel.albumPlaceholder], onSelect: { _ in })
}
