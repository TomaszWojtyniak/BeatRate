//
//  ArtistDetailsView.swift
//  ArtistDetailsUI
//
//  Created by Tomasz Wojtyniak on 17/06/2026.
//

#if !LOGIC_ONLY
import ArtistDetails
import CoreUI
import Models
import SwiftUI

/// The artist Core holds: it reads `state` and sends actions.
public struct ArtistDetailsView: View {
    let viewModel: ArtistDetailsViewModel
    @Environment(\.isRegularWidth) private var isRegularWidth
    @Environment(\.isCompactHeight) private var isCompactHeight

    public init(viewModel: ArtistDetailsViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        let state = viewModel.state
        switch state.phase {
        case .loading:
            ProgressView(String(localized: .artistLoading))
        case .failed:
            NoticeView(title: .artistErrorTitle, systemImage: "exclamationmark.triangle", message: .artistErrorMessage,
                       button: .artistErrorRetry) { viewModel.send(action: .retry) }
        case .ready:
            if let artist = state.artist { content(artist: artist, sections: state.sections) }
        }
    }

    private func content(artist: AppleMusicArtistData, sections: [ArtistSection]) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Spacing.xl) {
                header(artist)
                ForEach(sections, id: \.kind) { section in
                    HomeSectionView(
                        name: String(localized: section.kind.title),
                        albums: section.albums,
                        onSelect: { viewModel.send(action: .openAlbum(id: $0.id, section: section.kind)) },
                        onSeeAll: { viewModel.send(action: .seeAll(section.kind)) }
                    )
                }
            }
            .scenePadding(.horizontal)
            .pageTop()
            .padding(.bottom, Spacing.lg)
        }
        .toolbarTitleDisplayMode(.inline)
    }

    /// The photo beside the name, in line with the shelves: where the window is wide, since the
    /// fold of iPhone Duo runs through its middle, and where it is short, to leave room for the shelves.
    private var isHeaderInline: Bool { isRegularWidth || isCompactHeight }

    private func header(_ artist: AppleMusicArtistData) -> some View {
        let layout = isHeaderInline ? AnyLayout(HStackLayout(spacing: Spacing.lg)) : AnyLayout(VStackLayout(spacing: Spacing.sm))
        return layout {
            AlbumCoverImage(url: artist.imageUrl)
                .frame(width: Size.artistPhoto, height: Size.artistPhoto)
                .clipShape(.circle)
                .accessibilityHidden(true)
            VStack(alignment: isHeaderInline ? .leading : .center, spacing: Spacing.xxs) {
                Text(artist.name)
                    .textStyle(.pageTitle)
                    .accessibilityAddTraits(.isHeader)
                if !artist.genres.isEmpty {
                    Text(artist.genres.joined(separator: ", ")).textStyle(.detail)
                }
            }
            .multilineTextAlignment(isHeaderInline ? .leading : .center)
        }
        .frame(maxWidth: .infinity, alignment: isHeaderInline ? .leading : .center)
    }
}

extension ArtistSection.Kind {
    /// The section's name on screen and on its grid.
    public var title: LocalizedStringResource {
        switch self {
        case .latestRelease: .artistSectionLatestRelease
        case .albums: .artistSectionAlbums
        case .singles: .artistSectionSingles
        }
    }
}
#endif
