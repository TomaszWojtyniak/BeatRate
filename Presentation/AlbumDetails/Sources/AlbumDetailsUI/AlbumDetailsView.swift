//
//  AlbumDetailsView.swift
//  AlbumDetailsUI
//
//  Created by Tomasz Wojtyniak on 30/06/2025.
//

#if !LOGIC_ONLY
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
        switch viewModel.state.phase {
        case .loading:
            ProgressView(String(localized: .albumLoading))
        case .failed:
            NoticeView(title: .albumErrorTitle, systemImage: "exclamationmark.triangle",
                       message: .albumErrorMessage, button: .albumErrorRetry) { viewModel.send(action: .retry) }
        case .ready:
            if let album = viewModel.state.album {
                AlbumContent(viewModel: viewModel, album: album)
            }
        }
    }
}

/// The page wears its sleeve: the artwork's colour behind everything, white text on it.
private struct AlbumContent: View {
    let viewModel: AlbumDetailsViewModel
    let album: AlbumModel
    @Environment(\.isRegularWidth) private var isRegularWidth
    @Environment(\.isCompactHeight) private var isShort
    @Environment(\.openURL) private var openURL
    @State private var size = CGSize.zero
    /// iPhone Duo stands its bars on the trailing side.
    @State private var sideBar: CGFloat = 0
    /// A fold runs through the window, folded or flat: iPhone Duo's inner display.
    @State private var hasFold = false
    /// The artwork's colour, once known: view-only state (decision 14).
    @State private var sleeve: Color?
    @State private var isPastCover = false

    private var data: AppleMusicAlbumData { album.appleMusicAlbumData }
    private var color: Color { sleeve ?? .sleeveDefault }
    /// The system arranges views around a fold only in a regular width.
    private var splitsAtFold: Bool { hasFold && isRegularWidth }
    private var layout: AlbumPageLayout {
        AlbumPageLayout(size: size, sideBar: sideBar, isShort: isShort, hasFold: splitsAtFold)
    }

    var body: some View {
        let layout = layout
        page(layout)
            // The room the page gets, never its content: wrapped text rounds up to a pixel, and
            // the columns follow the measured width, so measuring the content would never settle.
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
            .onSleeve()
            .background { color.ignoresSafeArea() }
            .animation(AppAnimation.smooth, value: sleeve)
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.trailing } action: { sideBar = $0 }
            .onGeometryChange(for: Bool.self) { $0.hasFold } action: { hasFold = $0 }
            .navigationTitle(isPastCover ? data.title : "")
            .toolbarTitleDisplayMode(.inline)
            #if os(iOS)
            .toolbarColorScheme(.dark, for: .navigationBar)
            #endif
            .task(id: data.coverUrl) {
                guard let url = data.coverUrl else { return }
                sleeve = await SleeveColor.extract(from: url)
            }
    }

    @ViewBuilder private func page(_ layout: AlbumPageLayout) -> some View {
        if layout.isWide {
            let main = ScrollView { header(layout).padding(.vertical, isShort ? 0 : Spacing.lg) }
            let tracks = ScrollView { tracks(collapses: false) }
            // Each side scrolls on its own, so the rating stays in view down a long album.
            if splitsAtFold, #available(iOS 27.1, macOS 27.1, *) {
                FoldArrangement { main } secondary: { tracks }
            } else {
                HStack(spacing: 0) {
                    main.frame(width: layout.column)
                    tracks.frame(maxWidth: .infinity)
                }
            }
        } else {
            ScrollView {
                VStack(spacing: Spacing.xs) {
                    header(layout).padding(.top, layout.bleeds ? 0 : Spacing.lg)
                    tracks(collapses: true)
                }
            }
            .ignoresSafeArea(edges: layout.bleeds ? .top : [])
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y > $0.containerSize.width } action: { isPastCover = $1 }
        }
    }

    private func header(_ layout: AlbumPageLayout) -> some View {
        let state = viewModel.state
        return VStack(alignment: .leading, spacing: Spacing.lg) {
            if layout.isLow {
                HStack(spacing: Spacing.md) {
                    AlbumCover(url: data.coverUrl).frame(width: layout.cover)
                    titles
                }
            } else if layout.bleeds {
                bleedingCover
                titles.padding(.top, -Spacing.xl * 1.5) // over the faded end of the cover
            } else {
                AlbumCover(url: data.coverUrl, radius: Radius.large, isLarge: true).frame(width: layout.cover)
                titles
            }
            RatingCard(rating: state.myRating, average: album.averageRating, isLoggedIn: state.isLoggedIn,
                       isLoaded: state.hasLoadedRating) { viewModel.send(action: .rate($0)) }
            if let url = state.playUrl {
                Button {
                    viewModel.send(action: .play)
                    openURL(url)
                } label: {
                    Label(playLabel, systemImage: "play.fill")
                        .textStyle(.headline, color: color)
                        .frame(maxWidth: .infinity)
                }
                .mainButton(fill: .white)
            }
        }
        .padding(.horizontal, AlbumPageLayout.margin)
    }

    /// Edge to edge, and fading into its own colour. The shade at the top is for the status
    /// bar and the back button.
    private var bleedingCover: some View {
        AlbumCover(url: data.coverUrl, radius: 0, isLarge: true)
            .overlay {
                LinearGradient(stops: [.init(color: .black.opacity(0.5), location: 0), .init(color: .clear, location: 0.3)],
                               startPoint: .top, endPoint: .bottom)
                LinearGradient(stops: [.init(color: color.opacity(0), location: 0.6), .init(color: color, location: 1)],
                               startPoint: .top, endPoint: .bottom)
            }
            .padding(.horizontal, -AlbumPageLayout.margin)
    }

    private var titles: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(data.title)
                .textStyle(.display)
                .accessibilityAddTraits(.isHeader)
            Button {
                viewModel.send(action: .openArtist)
            } label: {
                HStack(spacing: Spacing.xxs) {
                    Text(data.artist).textStyle(.artist)
                    Image(systemName: "chevron.right").textStyle(.captionEmphasis).accessibilityHidden(true)
                }
                .multilineTextAlignment(.leading)
                .frame(minHeight: Size.touchTarget)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            Text([data.releaseDate?.formatted(.dateTime.year()), data.genre].compactMap(\.self).joined(separator: " · "))
                .textStyle(.detail)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func tracks(collapses: Bool) -> some View {
        AlbumTracklistView(tracks: data.tracks ?? [], collapses: collapses,
                           credits: [data.recordLabel, data.copyright].compactMap(\.self)) {
            viewModel.send(action: .toggleTracklist(expanded: $0))
        }
        .padding(.horizontal, AlbumPageLayout.margin)
        .padding(.vertical, Spacing.xs)
    }

    private var playLabel: String {
        viewModel.state.player == .spotify
            ? String(localized: .albumPlaySpotify) : String(localized: .albumPlayAppleMusic)
    }
}
#endif
