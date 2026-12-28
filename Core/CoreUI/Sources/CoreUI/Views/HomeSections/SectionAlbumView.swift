//
//  SectionAlbumView.swift
//  CoreUI
//
//  Created by Tomasz Wojtyniak on 26/06/2025.
//

import Models
import SwiftUI

/// An album in a shelf or a grid: its cover with the user's rating, title and artist.
/// It is as wide as its container makes it.
struct SectionAlbumView: View {
    let album: AlbumModel
    /// Names this cover among all on screen, so the album page can grow out of it.
    let source: String
    let onSelect: () -> Void
    @Environment(\.coverTaps) private var taps

    private var data: AppleMusicAlbumData { album.appleMusicAlbumData }

    var body: some View {
        Button {
            taps?.last = source
            onSelect()
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                AlbumCover(url: data.coverUrl, rating: album.userRating)
                    .zoomSource(source, in: taps)
                    .padding(.bottom, Spacing.xs)
                Text(data.title).textStyle(.itemTitle)
                Text(data.artist).textStyle(.caption)
            }
            .lineLimit(1)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(data.title), \(data.artist)")
        .accessibilityValue(album.userRating.flatMap { $0 > 0 ? $0.score : nil } ?? "")
    }
}

#Preview {
    SectionAlbumView(album: .albumPlaceholder, source: "preview") {}
        .frame(width: Size.shelfCover)
}
