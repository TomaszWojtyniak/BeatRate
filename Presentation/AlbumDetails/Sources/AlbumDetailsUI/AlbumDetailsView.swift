//
//  AlbumDetailsView.swift
//  AlbumDetailsUI
//
//  Created by Tomasz Wojtyniak on 30/06/2025.
//

#if os(iOS)
import AlbumDetails
import CoreUI
import Models
import SwiftUI

/// The album Core holds: it reads `state` and sends actions. Loading by id, the rating with
/// its rollback, the guest prompt and the play link all live in `AlbumDetailsViewModel`.
public struct AlbumDetailsView: View {
    let viewModel: AlbumDetailsViewModel

    public init(viewModel: AlbumDetailsViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        let state = viewModel.state
        switch state.phase {
        case .loading:
            ProgressView(String(localized: .albumLoading))
        case .failed:
            ContentUnavailableView {
                Label(String(localized: .albumErrorTitle), systemImage: "exclamationmark.triangle")
            } description: {
                Text(.albumErrorMessage)
            } actions: {
                Button(String(localized: .albumErrorRetry)) {
                    viewModel.send(action: .retry)
                }
                .buttonStyle(.borderedProminent)
            }
        case .ready:
            if let album = state.album {
                AlbumContent(viewModel: viewModel, album: album)
            }
        }
    }
}

private struct AlbumContent: View {
    let viewModel: AlbumDetailsViewModel
    let album: AlbumModel
    /// Cover colours for the backdrop: view-only state (decision 14).
    @State private var meshPrimary: Color?
    @State private var meshSecondary: Color?
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    /// Wider than tall: the window's shape, read from its bounds, never from the device
    /// or its orientation. With a regular width too (iPhone Duo opened wide) the album
    /// takes two columns; a compact one stays a single scrolling column.
    @State private var isWide = false
    @State private var identitySize: CGSize = .zero

    var body: some View {
        ZStack {
            MeshBackground(
                primary: meshPrimary ?? .accentPrimarySoft,
                secondary: meshSecondary ?? .accentSecondarySoft
            )
            .animation(AppAnimation.smooth, value: meshPrimary)

            if isWide, horizontalSizeClass == .regular {
                // Cover, title and artist beside everything else (iPhone Duo opened
                // wide or partially folded). The arrangement keeps both columns clear
                // of the fold.
                if #available(iOS 27.1, *) {
                    FoldArrangement {
                        identity
                    } secondary: {
                        column { details }
                    }
                } else {
                    HStack(spacing: .zero) {
                        identity
                        column { details }
                    }
                }
            } else if horizontalSizeClass == .regular {
                // Tall and roomy: a large cover with the title beside it.
                column {
                    HStack(alignment: .bottom, spacing: Spacing.lg) {
                        AlbumDetailsCoverView(album: album, size: Size.coverHeroLarge)
                        AlbumDetailsMainSectionView(album: album, alignment: .leading) {
                            viewModel.send(action: .openArtist)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.top, Spacing.xxs)
                    details
                }
            } else {
                // A compact width is one column that scrolls, whatever its shape
                // (iPhone, iPhone landscape, iPhone Duo closed). Two columns there
                // squeeze the cards and push them under the vertical tab bar.
                column {
                    heading
                        .padding(.top, Spacing.xxs)
                    details
                }
                .onGeometryChange(for: CGSize.self) { $0.size } action: { identitySize = $0 }
            }
        }
        .onGeometryChange(for: Bool.self) { $0.size.width > $0.size.height } action: { isWide = $0 }
        .loading(!viewModel.state.hasLoadedRating)
        .task(id: album.appleMusicAlbumData.coverUrl) {
            // Two dominant cover colours, pre-softened so they work as mesh halos.
            guard let coverUrl = album.appleMusicAlbumData.coverUrl,
                  let colors = await ArtworkColors.extract(from: coverUrl) else { return }
            meshPrimary = colors.primary.opacity(0.65)
            meshSecondary = colors.secondary.opacity(0.55)
        }
    }

    /// Unclipped, so the cards' shadows don't stop in a hard line where a column
    /// meets the one beside it.
    private func column(@ViewBuilder _ content: () -> some View) -> some View {
        ScrollView {
            VStack(spacing: Spacing.lg) {
                content()
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xl)
            .readableContentWidth()
        }
        .scrollClipDisabled()
        .softScrollEdges()
    }

    private var mainSection: some View {
        AlbumDetailsMainSectionView(album: album) {
            viewModel.send(action: .openArtist)
        }
    }

    /// The album's face beside the details in a wide, regular window: cover, title
    /// and artist, centred in their column.
    private var identity: some View {
        column {
            heading
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { identitySize = $0 }
    }

    /// Cover, title and artist. In a short window (iPhone landscape, iPhone Duo
    /// closed in landscape) the cover sits beside the title, so title, artist and
    /// genre show without scrolling.
    @ViewBuilder
    private var heading: some View {
        if verticalSizeClass == .compact {
            HStack(spacing: Spacing.md) {
                AlbumDetailsCoverView(album: album, size: besideTitleCoverSize)
                AlbumDetailsMainSectionView(album: album, alignment: .leading) {
                    viewModel.send(action: .openArtist)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            AlbumDetailsCoverView(album: album, size: identityCoverSize)
            mainSection
        }
    }

    /// Never wider than the column, as in the iPhone-compatibility window on iPad.
    private var identityCoverSize: CGFloat {
        guard identitySize.width > 0 else { return Size.coverHero }
        return max(.zero, min(Size.coverHero, identitySize.width - Spacing.lg * 2))
    }

    /// Beside the title: at most a thumbnail, and at most half of what the column
    /// leaves after its padding and the gap, so the title keeps the other half.
    private var besideTitleCoverSize: CGFloat {
        guard identitySize.width > 0 else { return Size.thumbnailLarge }
        let free = identitySize.width - Spacing.lg * 2 - Spacing.md
        return max(.zero, min(Size.thumbnailLarge, free / 2))
    }

    /// Everything about the album below its title: stats, the rating, the tracklist
    /// and the play link.
    @ViewBuilder
    private var details: some View {
        AlbumDetailsTilesView(album: album)

        RateAlbumView(rating: viewModel.state.myRating, canSave: viewModel.state.isLoggedIn) {
            viewModel.send(action: .rate($0))
        }

        listening
    }

    /// What to listen to: the tracklist and the play link.
    @ViewBuilder
    private var listening: some View {
        let state = viewModel.state
        if let tracks = album.appleMusicAlbumData.tracks, !tracks.isEmpty {
            AlbumTracklistView(tracks: tracks) { viewModel.send(action: .toggleTracklist(expanded: $0)) }
        }

        AlbumDetailsFooterView(
            album: album.appleMusicAlbumData,
            playUrl: state.playUrl,
            playLabel: state.player == .spotify
                ? String(localized: .albumPlaySpotify) : String(localized: .albumPlayAppleMusic),
            playPlayer: state.player
        ) {
            viewModel.send(action: .play)
        }
    }
}
#endif
