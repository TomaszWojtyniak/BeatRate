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
    /// Wider than tall: the window's shape, read from its bounds, never from the device
    /// or its orientation (iPhone Duo opened wide, any landscape window). One column
    /// there leaves the cover filling the height and the title under the tab bar.
    @State private var isWide = false

    var body: some View {
        ZStack {
            MeshBackground(
                primary: meshPrimary ?? .accentPrimarySoft,
                secondary: meshSecondary ?? .accentSecondarySoft
            )
            .animation(AppAnimation.smooth, value: meshPrimary)

            if isWide {
                // Cover and rating beside the tracklist. The arrangement keeps both
                // columns clear of the fold when iPhone Duo is partially folded.
                // `.split` shows only the primary view in a compact width (iPhone
                // landscape), where there is no fold to avoid anyway.
                if #available(iOS 27.1, *), horizontalSizeClass == .regular {
                    ArrangementView {
                        column { overview }
                    } secondary: {
                        column { listening }
                    }
                    .arrangementViewStyle(.split)
                } else {
                    HStack(spacing: .zero) {
                        column { overview }
                        column { listening }
                    }
                }
            } else {
                column {
                    overview
                    listening
                }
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

    private func column(@ViewBuilder _ content: () -> some View) -> some View {
        ScrollView {
            VStack(spacing: Spacing.lg) {
                content()
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xl)
            .readableContentWidth()
        }
        .softScrollEdges()
    }

    /// The album itself: cover, title and artist, stats and the rating.
    @ViewBuilder
    private var overview: some View {
        AlbumDetailsCoverView(album: album)
            .padding(.top, Spacing.xxs)

        AlbumDetailsMainSectionView(album: album) {
            viewModel.send(action: .openArtist)
        }

        AlbumDetailsTilesView(album: album)

        RateAlbumView(rating: viewModel.state.myRating, canSave: viewModel.state.isLoggedIn) {
            viewModel.send(action: .rate($0))
        }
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
