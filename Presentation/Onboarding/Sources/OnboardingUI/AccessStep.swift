//
//  AccessStep.swift
//  Onboarding
//

#if !LOGIC_ONLY
import CoreUI
import Onboarding
import SwiftUI

/// Why the system is about to ask, before it does. One button and no way around the system's
/// question (App Review 5.1.1); a refusal then offers the way on.
struct AccessStep: View {
    let viewModel: OnboardingViewModel
    @Environment(\.openURL) private var openURL

    private var state: OnboardingViewModel.State { viewModel.state }

    var body: some View {
        AdaptiveSplit {
            VStack(spacing: Spacing.xl) {
                Spacer(minLength: 0)
                text
                buttons
            }
            .padding(Spacing.lg)
            .scrollsWhenTooTall()
        } primary: {
            text
        } secondary: {
            buttons
        }
        .onSleeve()
        .background { Color.brand.ignoresSafeArea() }
        #if os(iOS)
        .toolbarColorScheme(.dark, for: .navigationBar)
        #endif
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            if let player = state.player { PlayerLogo(player: player) }
            Text(title)
                .textStyle(.pageTitle)
                .accessibilityAddTraits(.isHeader)
            Text(message).textStyle(.body)
            if state.failure == nil {
                Text(state.player == .spotify ? .onboardingAccessSpotify : .onboardingAccessAppleMusic).textStyle(.detail)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var title: LocalizedStringResource {
        switch state.failure {
        case nil: .onboardingAccessTitle
        case .spotify: .onboardingSpotifyFailedTitle
        case .musicAccess: .onboardingMusicRefusedTitle
        }
    }

    private var message: LocalizedStringResource {
        switch state.failure {
        case nil: .onboardingAccessMessage
        case .spotify: .onboardingSpotifyFailedMessage
        case .musicAccess: .onboardingMusicRefusedMessage
        }
    }

    @ViewBuilder private var buttons: some View {
        VStack(spacing: Spacing.xs) {
            switch state.failure {
            case nil:
                mainButton(.onboardingContinue) { viewModel.send(action: .connect) }
            case .spotify:
                mainButton(.onboardingRetry) { viewModel.send(action: .connect) }
                secondaryButton(.onboardingWithoutHistory) { viewModel.send(action: .continueWithoutHistory) }
            case .musicAccess(let offersSettings):
                if offersSettings {
                    mainButton(.pickerOpenSettings) {
                        viewModel.send(action: .openSettings)
                        guard let url = URL.appSettings else { return }
                        openURL(url)
                    }
                } else {
                    mainButton(.onboardingRetry) { viewModel.send(action: .connect) }
                }
                secondaryButton(.onboardingWithoutMusic) { viewModel.send(action: .continueWithoutMusic) }
            }
        }
        .disabled(state.isConnecting)
    }

    private func mainButton(_ title: LocalizedStringResource, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Group {
                if state.isConnecting {
                    ProgressView().tint(Color.brand)
                } else {
                    Text(title).textStyle(.headline, color: Color.brand)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .mainButton(fill: .white)
    }

    private func secondaryButton(_ title: LocalizedStringResource, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .textStyle(.headline)
                .frame(maxWidth: .infinity, minHeight: Size.touchTarget)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
#endif
