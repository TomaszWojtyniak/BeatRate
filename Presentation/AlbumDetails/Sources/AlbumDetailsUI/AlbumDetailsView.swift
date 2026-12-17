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
    /// A fold runs through the window, folded or flat: iPhone Duo's inner display.
    @State private var hasFold = false
    @State private var identitySize: CGSize = .zero

    var body: some View {
        ZStack {
            MeshBackground(
                primary: meshPrimary ?? .accentPrimarySoft,
                secondary: meshSecondary ?? .accentSecondarySoft
            )
            .animation(AppAnimation.smooth, value: meshPrimary)

            if isWide, horizontalSizeClass == .regular {
                if hasFold {
                    // Cover, title and artist beside everything else (iPhone Duo opened
                    // wide or partially folded). The arrangement splits at the fold,
                    // which a fixed-width side panel would cross.
                    // A fold is only ever found on iOS 27.1+.
                    if #available(iOS 27.1, *) {
                        FoldArrangement {
                            identity
                        } secondary: {
                            column { details }
                        }
                    }
                } else {
                    // A panel that stays put on the left, every track beside it
                    // (iPad in landscape). Each side scrolls on its own, so the cover,
                    // the rating and the play link stay in view down a long album.
                    HStack(spacing: .zero) {
                        column(readable: false) {
                            panel
                                .padding(.top, Spacing.xxs)
                        }
                        .frame(width: Size.sidePanel)
                        column(readable: false) {
                            music
                                .padding(.top, Spacing.xxs)
                        }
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
                    heading()
                        .padding(.top, Spacing.xxs)
                    details
                }
                .onGeometryChange(for: CGSize.self) { $0.size } action: { identitySize = $0 }
            }
        }
        .onGeometryChange(for: Bool.self) { $0.size.width > $0.size.height } action: { isWide = $0 }
        .onGeometryChange(for: Bool.self) { $0.hasFold } action: { hasFold = $0 }
        .loading(!viewModel.state.hasLoadedRating)
        .task(id: album.appleMusicAlbumData.coverUrl) {
            // Two dominant cover colours, pre-softened so they work as mesh halos.
            guard let coverUrl = album.appleMusicAlbumData.coverUrl,
                  let colors = await ArtworkColors.extract(from: coverUrl) else { return }
            meshPrimary = colors.primary.opacity(0.65)
            meshSecondary = colors.secondary.opacity(0.55)
        }
    }

    /// A scrolling column. It clips what scrolls out of it, so columns side by side
    /// or above and below the fold never draw into each other. `readable` caps it at
    /// the readable width; the side panel and the tracks beside it run their full width.
    private func column(readable: Bool = true, @ViewBuilder _ content: () -> some View) -> some View {
        ScrollView {
            VStack(spacing: Spacing.lg) {
                content()
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xl)
            .readableContentWidth(readable ? Size.readableContent : nil)
        }
        .softScrollEdges()
    }

    /// The album's side panel in a wide window without a fold (iPad in landscape):
    /// the cover, title, artist, genre with the year, the rating card with the
    /// listeners' average in place of the tiles, and the play link.
    private var panel: some View {
        let state = viewModel.state
        return VStack(alignment: .leading, spacing: Spacing.lg) {
            if verticalSizeClass == .compact {
                // A short window (iPhone Pro Max in landscape): a small cover beside the title.
                HStack(spacing: Spacing.md) {
                    AlbumDetailsCoverView(album: album, size: Size.thumbnailLarge)
                    panelTitle
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                AlbumDetailsCoverView(album: album,
                                      size: CoverSize.hero(inColumn: Size.sidePanel, largest: Size.coverHeroLarge))
                    .frame(maxWidth: .infinity)
                panelTitle
            }
            RateAlbumView(rating: state.myRating, canSave: state.isLoggedIn,
                          showsAverage: true, average: album.averageRating) {
                viewModel.send(action: .rate($0))
            }
            AlbumPlayLink(url: state.playUrl, label: playLabel, player: state.player) {
                viewModel.send(action: .play)
            }
        }
    }

    private var panelTitle: some View {
        AlbumDetailsMainSectionView(album: album, alignment: .leading, showsYear: true) {
            viewModel.send(action: .openArtist)
        }
    }

    /// Beside the panel: every track, then the label and copyright.
    @ViewBuilder
    private var music: some View {
        if let tracks = album.appleMusicAlbumData.tracks, !tracks.isEmpty {
            AlbumTracklistView(tracks: tracks, collapses: false)
        }
        AlbumCreditsView(album: album.appleMusicAlbumData)
    }

    private var playLabel: String {
        viewModel.state.player == .spotify
            ? String(localized: .albumPlaySpotify) : String(localized: .albumPlayAppleMusic)
    }

    private var mainSection: some View {
        AlbumDetailsMainSectionView(album: album) {
            viewModel.send(action: .openArtist)
        }
    }

    /// The album's face beside the details in a wide window with a fold (iPhone Duo
    /// opened wide): a large cover, title and artist at the top
    /// of their column, level with the details beside them.
    private var identity: some View {
        column {
            heading(largestCover: Size.coverHeroLarge)
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { identitySize = $0 }
    }

    /// Cover, title and artist as one block, so padding on it moves the block, not
    /// each part. In a short window (iPhone landscape, iPhone Duo closed in
    /// landscape) the cover sits beside the title, so title, artist and genre show
    /// without scrolling.
    @ViewBuilder
    private func heading(largestCover: CGFloat = Size.coverHero) -> some View {
        if verticalSizeClass == .compact {
            HStack(spacing: Spacing.md) {
                AlbumDetailsCoverView(album: album, size: CoverSize.besideTitle(inColumn: identitySize.width))
                AlbumDetailsMainSectionView(album: album, alignment: .leading) {
                    viewModel.send(action: .openArtist)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            // Never wider than the column, as in the iPhone-compatibility window on iPad.
            VStack(spacing: Spacing.lg) {
                AlbumDetailsCoverView(album: album, size: CoverSize.hero(inColumn: identitySize.width,
                                                                         largest: largestCover))
                mainSection
            }
        }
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
            playLabel: playLabel,
            playPlayer: state.player
        ) {
            viewModel.send(action: .play)
        }
    }
}
#endif
