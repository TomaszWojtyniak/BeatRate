//
//  WelcomeStep.swift
//  Onboarding
//

#if !LOGIC_ONLY
import CoreUI
import Onboarding
import SwiftUI

/// The brand screen: what the app is for, in one sentence, and the mark as large as the page.
struct WelcomeStep: View {
    let viewModel: OnboardingViewModel

    var body: some View {
        AdaptiveSplit {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                mark
                promise
                buttons
            }
            .padding(Spacing.lg)
        } primary: {
            LogomarkView(size: Size.markLarge)
            promise
        } secondary: {
            buttons
        }
        .onSleeve()
        .background { Color.brand.ignoresSafeArea() }
        #if os(iOS)
        .toolbarColorScheme(.dark, for: .navigationBar)
        #endif
    }

    /// As high as the room above the text, so it runs off the page's side but never under the clock.
    private var mark: some View {
        GeometryReader { proxy in
            LogomarkView(size: proxy.size.height)
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .bottomLeading)
        }
        .accessibilityHidden(true)
    }

    private var promise: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(.onboardingWelcomeTitle)
                .textStyle(.pageTitle)
                .accessibilityAddTraits(.isHeader)
            Text(.onboardingWelcomeMessage).textStyle(.body)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var buttons: some View {
        VStack(spacing: Spacing.xs) {
            Button { viewModel.send(action: .start) } label: {
                Text(.onboardingWelcomeStart)
                    .textStyle(.headline, color: Color.brand)
                    .frame(maxWidth: .infinity)
            }
            .mainButton(fill: .white)
            Button { viewModel.send(action: .signIn) } label: {
                Text(.onboardingWelcomeHaveAccount)
                    .textStyle(.headline)
                    .frame(maxWidth: .infinity, minHeight: Size.touchTarget)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }
}
#endif
