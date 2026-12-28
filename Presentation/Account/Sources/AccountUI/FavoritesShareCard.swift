//
//  FavoritesShareCard.swift
//  Account
//
//  Created by Claude on 22/07/2026.
//

#if !LOGIC_ONLY
import SwiftUI
import CoreUI

/// A single resolved favorite for the share card: artwork is pre-loaded into a
/// `PlatformImage` because `ImageRenderer` snapshots synchronously and won't wait for
/// async artwork loads.
struct ResolvedFavorite: Identifiable {
    let id: String
    let cover: PlatformImage?
    let title: String
    let artist: String
}

/// The exportable "My favorites" card. Built as a fixed-size view so
/// `ImageRenderer` produces a device-independent PNG. Its outer dimensions are
/// a deterministic export canvas — named local constants rather than layout
/// tokens — while all inner chrome uses the design system.
struct FavoritesShareCard: View {

    // Fixed export canvas (9:16). Not a responsive app view.
    static let canvasWidth: CGFloat = 360
    static let canvasHeight: CGFloat = 640

    let name: String
    let albums: [ResolvedFavorite]

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            HStack(spacing: Spacing.xs) {
                LogomarkView(size: Size.iconColumn)
                WordmarkView(style: .value)
            }
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(.favoritesCardTitle).textStyle(.title)
                if !name.isEmpty { Text(name).textStyle(.body) }
            }
            grid
            Spacer(minLength: 0)
            HStack {
                Text(.favoritesCardFooter).textStyle(.caption)
                Spacer()
                Text(.favoritesCardCount(count: albums.count)).textStyle(.captionEmphasis)
            }
        }
        .onSleeve()
        .padding(Spacing.lg)
        .frame(width: Self.canvasWidth, height: Self.canvasHeight)
        .background(Color.brand)
        .clipShape(.rect(cornerRadius: Radius.card))
        // The picture is the same whoever makes it.
        .environment(\.dynamicTypeSize, .large)
    }

    private var grid: some View {
        // Not lazy: `ImageRenderer` draws once.
        Grid(horizontalSpacing: Spacing.sm, verticalSpacing: Spacing.sm) {
            ForEach([0, 2], id: \.self) { row in
                GridRow {
                    ForEach(albums.dropFirst(row).prefix(2)) { favorite in
                        VStack(alignment: .leading, spacing: 0) {
                            cover(favorite.cover).padding(.bottom, Spacing.xxs)
                            Text(favorite.title).textStyle(.itemTitle)
                            Text(favorite.artist).textStyle(.caption)
                        }
                        .lineLimit(1)
                    }
                }
            }
        }
    }

    private func cover(_ image: PlatformImage?) -> some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image {
                    Image(platformImage: image).resizable().scaledToFill()
                } else {
                    Color.coverPlaceholder
                        .overlay { Image(systemName: "music.note").textStyle(.iconPlaceholder, color: .secondary) }
                }
            }
            .clipShape(.rect(cornerRadius: Radius.medium))
    }
}

#Preview {
    FavoritesShareCard(
        name: "Alex Rivera",
        albums: (0..<4).map {
            ResolvedFavorite(id: "\($0)", cover: nil, title: "Album Title \($0 + 1)", artist: "Artist Name")
        }
    )
}
#endif
