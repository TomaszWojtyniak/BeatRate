//
//  AlbumCoverImage.swift
//  CoreUI
//
//  Created by Tomasz Wojtyniak on 11/06/2026.
//

import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Remote album artwork with the standard music-note placeholder.
public struct AlbumCoverImage: View {

    @State private var image: Image?
    @State private var loadedUrl: URL?
    
    let url: URL?
    let contentMode: ContentMode
    let placeholderIconStyle: AppTextStyle

    public init(url: URL?, contentMode: ContentMode = .fill, placeholderIconStyle: AppTextStyle = .iconPlaceholder) {
        self.url = url
        self.contentMode = contentMode
        self.placeholderIconStyle = placeholderIconStyle
    }

    public var body: some View {
        ZStack {
            if let image {
                image
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                Rectangle()
                    .fill(Color.coverPlaceholder)
                    .overlay {
                        Image(systemName: "music.note")
                            .textStyle(placeholderIconStyle, color: .secondary)
                    }
            }
        }
        .task(id: url) {
            await loadIfNeeded()
        }
    }

    private func loadIfNeeded() async {
        if loadedUrl != url {
            image = nil
            loadedUrl = nil
        }
        guard image == nil, let url else { return }
        // URLSession.shared goes through the shared URLCache, so a retry
        // after scrolling back is usually served from cache.
        guard let (data, _) = try? await URLSession.shared.data(from: url) else { return }
        #if os(macOS)
        guard let nsImage = NSImage(data: data) else { return }
        image = Image(nsImage: nsImage)
        #else
        guard let uiImage = UIImage(data: data) else { return }
        image = Image(uiImage: uiImage)
        #endif
        loadedUrl = url
    }
}

extension URL {
    /// The same Apple Music artwork, `side` pixels wide: its size is part of its address
    /// (…/300x300bb.jpg). Any other address stays as it is.
    nonisolated func artwork(side: Int) -> URL {
        guard host()?.hasSuffix("mzstatic.com") == true else { return self }
        let resized = absoluteString.replacing(/\/\d+x\d+(?=[a-z\-]*\.[a-z]+$)/, with: "/\(side)x\(side)")
        return URL(string: resized) ?? self
    }
}

/// A square album cover: clipped, with the user's rating in its corner when there is one.
public struct AlbumCover: View {
    let url: URL?
    let radius: CGFloat
    let rating: Double?
    let isLarge: Bool

    /// The catalog's covers are 300 px, too few for a large one.
    private static let largeSide = 1200

    /// - Parameter isLarge: Draws a sharper picture over the usual one once it arrives.
    public init(url: URL?, radius: CGFloat = Radius.medium, rating: Double? = nil, isLarge: Bool = false) {
        self.url = url
        self.radius = radius
        self.rating = rating
        self.isLarge = isLarge
    }

    public var body: some View {
        // The square comes first: artwork that isn't one fills it instead of stretching it.
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay { AlbumCoverImage(url: url, placeholderIconStyle: radius == Radius.small ? .icon : .iconPlaceholder) }
            .overlay {
                if isLarge {
                    AsyncImage(url: url?.artwork(side: Self.largeSide)) { $0.resizable().scaledToFill() } placeholder: { Color.clear }
                }
            }
            .clipShape(.rect(cornerRadius: radius))
            .overlay(alignment: .bottomLeading) {
                // 0 means unrated.
                if let rating, rating > 0 {
                    RatingChip(rating: rating)
                        .padding(Spacing.xs)
                }
            }
            .accessibilityHidden(true)
    }
}

#Preview {
    AlbumCover(url: nil, rating: 8.5)
        .frame(width: Size.shelfCover)
}
