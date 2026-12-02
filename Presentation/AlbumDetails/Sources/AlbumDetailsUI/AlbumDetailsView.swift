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

    var body: some View {
        let state = viewModel.state
        ZStack {
            MeshBackground(
                primary: meshPrimary ?? .accentPrimarySoft,
                secondary: meshSecondary ?? .accentSecondarySoft
            )
            .animation(AppAnimation.smooth, value: meshPrimary)

            ScrollView {
                VStack(spacing: Spacing.lg) {
                    AlbumDetailsCoverView(album: album)
                        .padding(.top, Spacing.xxs)

                    AlbumDetailsMainSectionView(album: album) {
                        viewModel.send(action: .openArtist)
                    }

                    AlbumDetailsTilesView(album: album)

                    RateAlbumView(rating: state.myRating, canSave: state.isLoggedIn) { viewModel.send(action: .rate($0)) }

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
                .padding(.horizontal, Spacing.lg)
                .padding(.bottom, Spacing.xl)
            }
            .softScrollEdges()
        }
        .loading(!state.hasLoadedRating)
        .task(id: album.appleMusicAlbumData.coverUrl) {
            // Two dominant cover colours, pre-softened so they work as mesh halos.
            guard let coverUrl = album.appleMusicAlbumData.coverUrl,
                  let colors = await ArtworkColors.extract(from: coverUrl) else { return }
            meshPrimary = colors.primary.opacity(0.65)
            meshSecondary = colors.secondary.opacity(0.55)
        }
    }
}
#endif
