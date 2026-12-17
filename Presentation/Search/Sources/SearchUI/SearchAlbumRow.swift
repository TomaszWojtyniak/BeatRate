//
//  SearchAlbumRow.swift
//  Search
//
//  Created by Tomasz Wojtyniak on 25/10/2025.
//

#if !LOGIC_ONLY
import SwiftUI
import Models
import CoreUI

struct SearchAlbumRow: View {
    let album: AppleMusicAlbumData

    var body: some View {
        HStack(spacing: Spacing.sm) {
            // Album Artwork
            AlbumCoverImage(url: album.coverUrl, placeholderIconStyle: nil)
                .frame(width: Size.thumbnailSmall, height: Size.thumbnailSmall)
                .clipShape(RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
                .appShadow(.low)

            // Album Info
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(album.title)
                    .textStyle(.bodyEmphasis)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Text(album.artist)
                    .textStyle(.caption)
                    .lineLimit(1)

                if let genre = album.genre {
                    Text(genre)
                        .textStyle(.label, foreground: .tertiary)
                }
            }

            Spacer(minLength: 0)

            Image(systemName: "chevron.right")
                .textStyle(.iconRowAccessory, foreground: .tertiary)
        }
        .padding(.vertical, Spacing.xxs)
        .contentShape(Rectangle())
    }
}

#Preview {
    SearchAlbumRow(album: .albumPlaceholder)
        .padding()
}
#endif
