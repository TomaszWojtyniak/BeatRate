//
//  ArtistDetailsView.swift
//  ArtistDetailsUI
//
//  Created by Tomasz Wojtyniak on 17/06/2026.
//

#if os(iOS)
import ArtistDetails
import CoreUI
import Models
import SwiftUI

/// The artist Core holds: it reads `state` and sends actions.
public struct ArtistDetailsView: View {
    let viewModel: ArtistDetailsViewModel

    public init(viewModel: ArtistDetailsViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        let state = viewModel.state
        Group {
            switch state.phase {
            case .loading: Color.clear
            case .failed: failedView
            case .ready:
                if let artist = state.artist { content(artist: artist, sections: state.sections) }
            }
        }
        .loading(state.phase == .loading, message: String(localized: .artistLoading))
    }

    private func content(artist: AppleMusicArtistData, sections: [ArtistSection]) -> some View {
        ScrollView {
            GlassEffectContainer(spacing: Spacing.md) {
                LazyVStack(spacing: Spacing.md) {
                    ArtistHeaderView(artist: artist)
                        .padding(.horizontal, Spacing.md)

                    ForEach(sections, id: \.kind) { section in
                        HomeSectionView(
                            name: String(localized: section.kind.title),
                            albums: section.albums,
                            onSelect: { viewModel.send(action: .openAlbum(id: $0.id, section: section.kind)) },
                            onSeeAll: { viewModel.send(action: .seeAll(section.kind)) }
                        )
                        .padding(Spacing.lg)
                        .roundedMaterialBackground()
                        .padding(.horizontal, Spacing.md)
                    }
                }
                .padding(.bottom, Spacing.lg)
            }
        }
        .meshBackground()
        .softScrollEdges()
    }

    private var failedView: some View {
        ContentUnavailableView {
            Label(String(localized: .artistErrorTitle), systemImage: "exclamationmark.triangle")
        } description: {
            Text(.artistErrorMessage)
        } actions: {
            Button(String(localized: .artistErrorRetry)) {
                viewModel.send(action: .retry)
            }
            .buttonStyle(.borderedProminent)
        }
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
