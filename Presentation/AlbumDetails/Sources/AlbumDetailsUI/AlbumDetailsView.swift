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
                    // wide or partially folded). The arrangement keeps both columns
                    // clear of the fold, which a header across the window would cross.
                    // A fold is only ever found on iOS 27.1+.
                    if #available(iOS 27.1, *) {
                        FoldArrangement {
                            identity
                        } secondary: {
                            column { details }
                        }
                    }
                } else {
                    // A header across the window, every track under it (iPad in
                    // landscape), as an album opens in Apple Music.
                    column(readable: false) {
                        header
                            .padding(.top, Spacing.xxs)
                        music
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
    /// the readable width; the header layout runs the full width of the window.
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

    /// The album across a wide window without a fold (iPad in landscape): the cover,
    /// then title, artist, genre with the year and the play link, and the rating card
    /// with the listeners' average in place of the tiles. A window without room for
    /// all three in a row puts the card under the cover and title.
    private var header: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .bottom, spacing: Spacing.xl) {
                headerCover
                headerTitle
                    .frame(idealWidth: Size.headerText, maxWidth: .infinity, alignment: .leading)
                headerRating
                    .frame(width: Size.headerCard)
            }
            VStack(alignment: .leading, spacing: Spacing.lg) {
                HStack(alignment: .bottom, spacing: Spacing.xl) {
                    headerCover
                    headerTitle
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                headerRating
                    .frame(maxWidth: Size.headerCard)
            }
        }
    }

    /// A short window (iPhone Pro Max in landscape) keeps the cover small.
    private var headerCover: some View {
        AlbumDetailsCoverView(album: album,
                              size: verticalSizeClass == .compact ? Size.thumbnailLarge : Size.coverHero)
    }

    private var headerTitle: some View {
        let state = viewModel.state
        return VStack(alignment: .leading, spacing: Spacing.lg) {
            AlbumDetailsMainSectionView(album: album, alignment: .leading,
                                        titleStyle: verticalSizeClass == .compact ? .title : .displayLarge,
                                        showsYear: true) {
                viewModel.send(action: .openArtist)
            }
            AlbumPlayLink(url: state.playUrl, label: playLabel, player: state.player, fillsWidth: false) {
                viewModel.send(action: .play)
            }
        }
    }

    private var headerRating: some View {
        RateAlbumView(rating: viewModel.state.myRating, canSave: viewModel.state.isLoggedIn,
                      showsAverage: true, average: album.averageRating) {
            viewModel.send(action: .rate($0))
        }
    }

    /// Under the header: every track in two columns, then the label and copyright.
    @ViewBuilder
    private var music: some View {
        if let tracks = album.appleMusicAlbumData.tracks, !tracks.isEmpty {
            AlbumTracklistView(tracks: tracks, collapses: false, columns: 2)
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

    /// The album's face beside the details in a wide, regular window (iPad in
    /// landscape, iPhone Duo opened wide): a large cover, title and artist at the top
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
