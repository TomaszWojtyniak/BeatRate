//
//  HomeSectionView.swift
//  CoreUI
//
//  Created by Tomasz Wojtyniak on 26/06/2025.
//

import Models
import SwiftUI

/// A shelf of albums as Apple Music draws one: the title leads to "See all", the covers run
/// on to the screen's edges. Put it in a page with `.scenePadding(.horizontal)`.
public struct HomeSectionView<Extra: View>: View {
    static var seeAllThreshold: Int { 10 }

    let name: String
    let showsTitle: Bool
    let albums: [AlbumModel]
    let onSelect: (AlbumModel) -> Void
    let onSeeAll: (() -> Void)?
    let extra: Extra

    @ScaledMetric(relativeTo: .subheadline) private var cover = Size.shelfCover
    @Environment(\.isRegularWidth) private var isRegularWidth

    /// - Parameters:
    ///   - showsTitle: Pass `false` when the caller draws the title with its own buttons.
    ///   - extra: Drawn after the last album, as wide as one.
    public init(name: String, showsTitle: Bool = true, albums: [AlbumModel], onSelect: @escaping (AlbumModel) -> Void,
                onSeeAll: (() -> Void)? = nil, @ViewBuilder extra: () -> Extra) {
        self.name = name
        self.showsTitle = showsTitle
        self.albums = albums
        self.onSelect = onSelect
        self.onSeeAll = onSeeAll
        self.extra = extra()
    }

    /// With a "See all" destination the row is capped; without one it shows everything.
    static func visibleAlbums(_ albums: [AlbumModel], canSeeAll: Bool) -> [AlbumModel] {
        canSeeAll ? Array(albums.prefix(seeAllThreshold)) : albums
    }

    private var coverWidth: CGFloat {
        min(isRegularWidth ? cover * Size.shelfRegularScale : cover, Size.shelfCoverMax)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            if showsTitle { title }
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: Spacing.md) {
                    ForEach(Self.visibleAlbums(albums, canSeeAll: onSeeAll != nil)) { album in
                        SectionAlbumView(album: album, source: "\(name)-\(album.id)") { onSelect(album) }
                            .frame(width: coverWidth)
                    }
                    extra.frame(width: coverWidth)
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
        }
    }

    @ViewBuilder private var title: some View {
        if albums.count > Self.seeAllThreshold, let onSeeAll {
            Button(action: onSeeAll) {
                HStack(spacing: Spacing.xxs) {
                    Text(name).textStyle(.section)
                    Image(systemName: "chevron.right").textStyle(.headline, color: .secondary)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint(String(localized: .homeSectionSeeAll))
            .accessibilityAddTraits(.isHeader)
        } else {
            Text(name)
                .textStyle(.section)
                .accessibilityAddTraits(.isHeader)
        }
    }
}

public extension HomeSectionView where Extra == EmptyView {
    init(name: String, albums: [AlbumModel], onSelect: @escaping (AlbumModel) -> Void, onSeeAll: (() -> Void)? = nil) {
        self.init(name: name, albums: albums, onSelect: onSelect, onSeeAll: onSeeAll) { EmptyView() }
    }
}

#Preview {
    HomeSectionView(name: "New Releases", albums: [.albumPlaceholder], onSelect: { _ in })
        .scenePadding()
}
