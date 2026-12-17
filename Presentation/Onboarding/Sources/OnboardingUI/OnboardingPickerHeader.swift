//
//  OnboardingPickerHeader.swift
//  Onboarding
//

#if !LOGIC_ONLY
import SwiftUI
import CoreUI

struct OnboardingPickerHeader: View {
    let isOnboarding: Bool

    var body: some View {
        if isOnboarding {
            VStack(spacing: Spacing.sm) {
                Text(.pickerHeaderTitle)
                    .textStyle(.title, color: .primaryTextOnDark)
                    .multilineTextAlignment(.center)

                Text(.pickerHeaderSubtitleOnboarding)
                    .textStyle(.body, color: .secondaryTextOnDark)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Spacing.lg)
            }
        } else {
            // In Settings (change mode) the navbar already shows "Main music player",
            // so we only need a single helper line.
            Text(.pickerHeaderSubtitle)
                .textStyle(.body, color: .secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Spacing.lg)
        }
    }
}
#endif
