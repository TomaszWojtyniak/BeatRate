//
//  ArtistHeaderView.swift
//  ArtistDetails
//
//  Created by Tomasz Wojtyniak on 15/06/2026.
//

#if os(iOS)
import SwiftUI
import Models
import CoreUI

/// Artist name and photo: centred over the cards on a compact width; on a regular
/// one photo and name lead, in line with the shelf titles, so nothing sits centred
/// on the fold of iPhone Duo.
struct ArtistHeaderView: View {

    let artist: AppleMusicArtistData
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    var body: some View {
        if horizontalSizeClass == .regular {
            HStack(spacing: Spacing.lg) {
                photo
                name
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Spacing.lg)
        } else {
            VStack(spacing: Spacing.md) {
                name
                    .multilineTextAlignment(.center)
                photo
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.horizontal, Spacing.md)
        }
    }

    private var name: some View {
        Text(artist.name)
            .textStyle(.displayLarge)
            .lineLimit(2)
    }

    private var photo: some View {
        AlbumCoverImage(url: artist.imageUrl, contentMode: .fill, placeholderIconStyle: .iconPlaceholder)
            .frame(width: Size.thumbnailLarge, height: Size.thumbnailLarge)
            .clipShape(Circle())
            .appShadow(.high)
    }
}

#Preview {
    ArtistHeaderView(artist: .artistPlaceholder)
        .padding()
        .background(Color.backgroundColor)
}
#endif
