//
//  AlbumDetailsFooterView.swift
//  AlbumDetails
//

#if os(iOS)
import SwiftUI
import Models
import CoreUI
import CoreApp

/// The play link above the label and copyright, at the end of a single column.
struct AlbumDetailsFooterView: View {
    let album: AppleMusicAlbumData
    let playUrl: URL?
    let playLabel: String
    let playPlayer: MusicPlayer?
    var onPlayTap: () -> Void = {}

    var body: some View {
        VStack(spacing: Spacing.md) {
            AlbumPlayLink(url: playUrl, label: playLabel, player: playPlayer, onTap: onPlayTap)
            AlbumCreditsView(album: album)
        }
    }
}

/// The link that plays the album in the main player, in that player's colours.
/// Nothing without a link (a guest).
struct AlbumPlayLink: View {
    let url: URL?
    let label: String
    let player: MusicPlayer?
    /// False beside the title in a wide header: the pill takes its label's width.
    var fillsWidth = true
    var onTap: () -> Void = {}

    var body: some View {
        if let url {
            Link(destination: url) {
                HStack(spacing: Spacing.xs) {
                    Image(systemName: "play.fill")
                        .textStyle(.bodyEmphasis, color: .white)

                    Text(label)
                        .textStyle(.bodyEmphasis, color: .white)
                }
                .padding(.horizontal, Spacing.lg)
                .padding(.vertical, Spacing.xs)
                .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: Size.signInButton)
                .background(Capsule().fill(playerBackground))
            }
            .appShadow(.medium)
            // Link has no action closure; observe the tap without stealing it.
            .simultaneousGesture(TapGesture().onEnded { onTap() })
        }
    }

    private var playerBackground: AnyShapeStyle {
        switch player {
        case .spotify: AnyShapeStyle(Color.spotifyGradient)
        default: AnyShapeStyle(Color.appleMusicGradient)
        }
    }
}

/// The record label and copyright, centred. Nothing when the album has neither.
struct AlbumCreditsView: View {
    let album: AppleMusicAlbumData

    var body: some View {
        if album.recordLabel != nil || album.copyright != nil {
            VStack(spacing: Spacing.xxs) {
                if let label = album.recordLabel {
                    Text(label)
                        .textStyle(.caption, color: .secondaryText)
                }
                if let copyright = album.copyright {
                    Text(copyright)
                        .textStyle(.caption, color: .secondaryText)
                }
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Spacing.md)
        }
    }
}

#Preview {
    AlbumDetailsFooterView(
        album: AppleMusicAlbumData(
            id: "1",
            title: "Title",
            artist: "Artist",
            coverUrl: nil,
            releaseDate: nil,
            genre: nil,
            recordLabel: "Example Records",
            copyright: "℗ 2024 Example Records",
            appleMusicUrl: URL(string: "https://music.apple.com")
        ),
        playUrl: URL(string: "https://music.apple.com"),
        playLabel: "Open in Apple Music",
        playPlayer: .appleMusic
    )
    .padding()
    .meshBackground()
}
#endif
