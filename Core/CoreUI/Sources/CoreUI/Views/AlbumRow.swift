//
//  AlbumRow.swift
//  CoreUI
//

import Models
import SwiftUI

/// An album in a list: search results, recent albums, favorites, ratings.
public struct AlbumRow: View {
    let album: AppleMusicAlbumData
    let rating: Double?
    let showsGenre: Bool

    public init(album: AppleMusicAlbumData, rating: Double? = nil, showsGenre: Bool = false) {
        self.album = album
        self.rating = rating
        self.showsGenre = showsGenre
    }

    private var detail: String {
        [album.artist, showsGenre ? album.genre : nil].compactMap(\.self).joined(separator: " · ")
    }

    public var body: some View {
        HStack(spacing: Spacing.sm) {
            AlbumCover(url: album.coverUrl, radius: Radius.small)
                .frame(width: Size.rowCover)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(album.title).textStyle(.headline)
                Text(detail).textStyle(.detail)
            }
            .lineLimit(2)
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            if let rating {
                Text(rating.score)
                    .textStyle(.value, color: Color.ink)
                    .fixedSize()
            }
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
