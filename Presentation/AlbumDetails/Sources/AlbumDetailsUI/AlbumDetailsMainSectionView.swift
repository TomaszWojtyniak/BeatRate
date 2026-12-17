//
//  AlbumDetailsMainSectionView.swift
//  AlbumDetails
//
//  Created by Tomasz Wojtyniak on 31/07/2025.
//

#if os(iOS)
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
    /// `.displayLarge` in the header that runs across a wide window.
    var titleStyle: AppTextStyle = .title
    /// The release year beside the genre, where no "Released" tile shows it.
    var showsYear = false
    let artistButtonTappped: () -> Void

    private var textAlignment: TextAlignment { alignment == .leading ? .leading : .center }

    var body: some View {
        VStack(alignment: alignment, spacing: Spacing.md) {
            VStack(alignment: alignment, spacing: Spacing.xxs) {
                Text(album.appleMusicAlbumData.title)
                    .textStyle(titleStyle)
                    .multilineTextAlignment(textAlignment)
                    .lineLimit(3)

                Button {
                    artistButtonTappped()
                } label: {
                    HStack(spacing: Spacing.xxs) {
                        Text(album.appleMusicAlbumData.artist)
                            .textStyle(.secondaryDetail, color: .accentPrimaryText)
                            .multilineTextAlignment(textAlignment)
                            .lineLimit(2)
                        Image(systemName: "chevron.right")
                            .textStyle(.iconRowAccessory, color: .accentPrimaryText)
                    }
                }
            }
            .padding(.horizontal, alignment == .leading ? 0 : Spacing.md)

            if genre != nil || releaseYear != nil {
                HStack(spacing: Spacing.sm) {
                    if let genre {
                        genreChip(genre)
                    }
                    if let releaseYear {
                        HStack(spacing: Spacing.xs) {
                            Image(systemName: "calendar")
                                .textStyle(.iconLabel, color: .accentSecondary)
                            Text(releaseYear, format: .dateTime.year())
                                .textStyle(.captionEmphasis, color: .secondaryText)
                        }
                    }
                }
            }
        }
    }

    private var genre: String? { album.appleMusicAlbumData.genre }

    private var releaseYear: Date? { showsYear ? album.appleMusicAlbumData.releaseDate : nil }

    private func genreChip(_ genre: String) -> some View {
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

#Preview {
    AlbumDetailsMainSectionView(album: AlbumModel.albumPlaceholder, artistButtonTappped: {})
        .padding()
        .background(Color.backgroundColor)
}
#endif
