//
//  AlbumDetailsMainSectionView.swift
//  AlbumDetails
//
//  Created by Tomasz Wojtyniak on 31/07/2025.
//

#if !LOGIC_ONLY
import SwiftUI
import Models
import CoreUI

/// Centered album cover — a 280×280 rounded square with depth shadow.
struct AlbumDetailsCoverView: View {
    let album: AlbumModel
    var size: CGFloat = Size.coverHero

    var body: some View {
        AlbumCoverImage(url: album.appleMusicAlbumData.coverUrl, contentMode: .fit, placeholderIconStyle: .iconHero)
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
            .appShadow(.high)
    }
}

struct AlbumDetailsMainSectionView: View {

    let album: AlbumModel
    /// `.leading` beside the cover on a wide window, `.center` under it.
    var alignment: HorizontalAlignment = .center
    let artistButtonTappped: () -> Void

    private var textAlignment: TextAlignment { alignment == .leading ? .leading : .center }

    var body: some View {
        VStack(alignment: alignment, spacing: Spacing.md) {
            VStack(alignment: alignment, spacing: Spacing.xxs) {
                Text(album.appleMusicAlbumData.title)
                    .textStyle(.title)
                    .multilineTextAlignment(textAlignment)
                    .lineLimit(3)

                Button {
                    artistButtonTappped()
                } label: {
                    HStack(spacing: Spacing.xxs) {
                        Text(album.appleMusicAlbumData.artist)
                            .textStyle(.secondaryDetail, color: .accentPrimary)
                            .multilineTextAlignment(textAlignment)
                            .lineLimit(2)
                        Image(systemName: "chevron.right")
                            .textStyle(.iconRowAccessory, color: .accentPrimary)
                    }
                }
            }
            .padding(.horizontal, alignment == .leading ? 0 : Spacing.md)

            // Genre chip (if available)
            if let genre = album.appleMusicAlbumData.genre {
                HStack(spacing: Spacing.xs) {
                    Image(systemName: "music.note.list")
                        .textStyle(.iconChip, color: .accentSecondary)
                    Text(genre)
                        .textStyle(.captionEmphasis, color: .accentSecondary)
                }
                .padding(.horizontal, Spacing.sm)
                .padding(.vertical, Spacing.xxs)
                .background(
                    Capsule()
                        .fill(Color.accentSecondaryTint)
                )
                .overlay(
                    Capsule()
                        .stroke(Color.accentSecondary.opacity(0.25), lineWidth: Stroke.hairline)
                )
            }
        }
    }
}

#Preview {
    AlbumDetailsMainSectionView(album: AlbumModel.albumPlaceholder, artistButtonTappped: {})
        .padding()
        .background(Color.backgroundColor)
}
#endif
