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

    private var state: OnboardingViewModel.State { viewModel.state }
    private var data: AppleMusicAlbumData { album.appleMusicAlbumData }
    private var color: Color { sleeve ?? .sleeveDefault }
    private var rating: Double { state.ratings[album.id] ?? 0 }

    var body: some View {
        AdaptiveSplit {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.lg) { header; controls }
                    .padding(Spacing.lg)
            }
        } primary: {
            header
        } secondary: {
            controls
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
                    .accessibilityAddTraits(.isHeader)
                Text(data.artist).textStyle(.artist)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var controls: some View {
        VStack(spacing: Spacing.sm) {
            RatingCard(rating: rating, average: album.averageRating, isLoggedIn: true, isLoaded: true, saysSaved: false) {
                viewModel.send(action: .rate($0))
            }
            Button { viewModel.send(action: .next) } label: {
                Text(state.isLastAlbum ? .onboardingRateDone : .onboardingRateNext)
                    .textStyle(.headline, color: color)
                    .frame(maxWidth: .infinity)
            }
            .mainButton(fill: .white)
            .disabled(rating == 0)
            Button { viewModel.send(action: .skipAlbum) } label: {
                Text(.onboardingRateSkip)
                    .textStyle(.headline)
                    .frame(maxWidth: .infinity, minHeight: Size.touchTarget)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }
}
#endif
