//
//  AlbumDetailsTilesView.swift
//  AlbumDetails
//
//  Created by Tomasz Wojtyniak on 31/07/2025.
//

#if !LOGIC_ONLY
import AlbumDetails
import SwiftUI
import CoreUI
import Models

struct AlbumDetailsTilesView: View {

    let album: AlbumModel

    var body: some View {
        HStack(spacing: Spacing.sm) {
            StatTile(label: String(localized: .albumTileRating),
                     systemImage: "star.fill",
                     iconColor: Color.accentPrimary,
                     tint: Color.accentPrimaryTint) {
                AverageRatingValue(average: album.averageRating)
            }

            if let releaseDate = album.appleMusicAlbumData.releaseDate {
                StatTile(label: String(localized: .albumTileReleased),
                         systemImage: "calendar",
                         iconColor: Color.accentSecondary,
                         tint: Color.accentSecondaryTint) {
                    Text(releaseDate, format: .dateTime.year())
                        .textStyle(.statValue)
                }
            }
        }
    }
}

/// The listeners' average, or a dash until someone has rated the album.
struct AverageRatingValue: View {
    let average: Double?

    var body: some View {
        if let average {
            Text(average, format: .number.precision(.fractionLength(1)))
                .textStyle(.statValue)
        } else {
            Text(verbatim: "-")
                .textStyle(.statValue, color: .secondaryText)
        }
    }
}

#Preview {
    VStack {
        AlbumDetailsTilesView(album: AlbumModel.albumPlaceholder)
    }
    .padding()
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color.backgroundColor)
}
#endif
