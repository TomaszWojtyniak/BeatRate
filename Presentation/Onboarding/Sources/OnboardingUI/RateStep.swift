//
//  RateStep.swift
//  Onboarding
//

#if !LOGIC_ONLY
import AlbumDetailsUI
import CoreUI
import Models
import Onboarding
import SwiftUI

/// One album on its sleeve's colour, with the rating card of the album page.
struct RateStep: View {
    let viewModel: OnboardingViewModel
    let album: AlbumModel
    /// The artwork's colour, once known: view-only state, as on the album page.
    @State private var sleeve: Color?
    @Environment(\.dynamicTypeSize) private var typeSize

    private var state: OnboardingViewModel.State { viewModel.state }
    private var data: AppleMusicAlbumData { album.appleMusicAlbumData }
    private var color: Color { sleeve ?? .sleeveDefault }
    private var rating: Double { state.ratings[album.id] ?? 0 }

    var body: some View {
        AdaptiveSplit {
            // The button is always in reach, and below the page rather than over it: a large
            // title would show through a bar.
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: Spacing.lg) { header; card }
                        .padding(Spacing.lg)
                }
                next.padding(.horizontal, Spacing.lg).padding(.vertical, Spacing.sm)
            }
        } primary: {
            header
        } secondary: {
            VStack(spacing: Spacing.sm) { card; next }
        }
        .onSleeve()
        .background { color.ignoresSafeArea() }
        .animation(AppAnimation.smooth, value: sleeve)
        .navigationTitle(String(localized: .onboardingRateProgress(index: state.rateIndex + 1, count: state.selected.count)))
        #if os(iOS)
        .toolbarColorScheme(.dark, for: .navigationBar)
        #endif
        .task(id: data.coverUrl) {
            guard let url = data.coverUrl else { return }
            sleeve = await SleeveColor.extract(from: url)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            AlbumCover(url: data.coverUrl, radius: Radius.large, isLarge: true)
                .frame(maxWidth: Size.shelfCoverMax)
                .frame(maxWidth: .infinity)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(data.title)
                    .textStyle(.pageTitle)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                    .accessibilityAddTraits(.isHeader)
                Text(data.artist).textStyle(.artist)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var card: some View {
        RatingCard(rating: rating, average: album.averageRating, isLoggedIn: true, isLoaded: true, saysSaved: false) {
            viewModel.send(action: .rate($0))
        }
    }

    private var next: some View {
        Button { viewModel.send(action: .next) } label: {
            Text(state.isLastAlbum ? .onboardingRateDone : .onboardingRateNext)
                // The sleeve's colour is lost on the faded capsule of a disabled button.
                .textStyle(.headline, color: rating == 0 ? .white : color)
                .frame(maxWidth: .infinity)
        }
        .mainButton(fill: .white)
        .disabled(rating == 0)
    }
}
#endif
