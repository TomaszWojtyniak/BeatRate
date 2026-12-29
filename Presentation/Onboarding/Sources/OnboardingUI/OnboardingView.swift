//
//  OnboardingView.swift
//  Onboarding
//

#if !LOGIC_ONLY
import CoreUI
import Onboarding
import SwiftUI

/// The first launch, as `OnboardingViewModel` decides it: one page per step.
public struct OnboardingView: View {
    let viewModel: OnboardingViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(viewModel: OnboardingViewModel) {
        self.viewModel = viewModel
    }

    private var step: OnboardingViewModel.State.Step { viewModel.state.step }

    /// Ink is lost on the brand blue and on a sleeve's colour.
    private var barTint: Color { step == .access || step == .rate ? .white : .ink }

    public var body: some View {
        NavigationStack {
            page
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .transition(.opacity)
                .toolbarTitleDisplayMode(.inline)
                .toolbar {
                    if step != .welcome && step != .save {
                        ToolbarItem(placement: .cancellationAction) {
                            Button(String(localized: .onboardingBack), systemImage: "chevron.left") {
                                viewModel.send(action: .back)
                            }
                            .disabled(viewModel.state.isConnecting)
                            .tint(barTint)
                        }
                    }
                    if step == .rate {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(String(localized: .onboardingSkip)) { viewModel.send(action: .skipAlbum) }
                                .accessibilityLabel(String(localized: .onboardingRateSkip))
                                .tint(barTint)
                        }
                    }
                    if step == .albums {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(String(localized: .onboardingSkip)) { viewModel.send(action: .skipAlbums) }
                        }
                    }
                }
        }
        .animation(reduceMotion ? nil : AppAnimation.standard, value: step)
    }

    @ViewBuilder private var page: some View {
        switch step {
        case .welcome: WelcomeStep(viewModel: viewModel)
        case .player: PlayerStep(viewModel: viewModel)
        case .access: AccessStep(viewModel: viewModel)
        case .albums: AlbumsStep(viewModel: viewModel)
        case .rate:
            if let album = viewModel.state.current {
                RateStep(viewModel: viewModel, album: album)
                    .id(album.id) // the card starts over with every album
            }
        case .save: SaveStep(viewModel: viewModel)
        }
    }
}
#endif
