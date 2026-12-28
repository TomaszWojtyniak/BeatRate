//
//  SplashContentView.swift
//  Splash
//

#if !LOGIC_ONLY
import SwiftUI
import CoreUI

struct SplashContentView: View {
    /// Why the sections are being fetched again, or nil on the first attempt.
    let retryMessage: String?

    var body: some View {
        VStack(spacing: Spacing.sm) {
            LogomarkView(size: Size.markLarge)
            WordmarkView()
            Text(.splashTagline).textStyle(.body)
            VStack(spacing: Spacing.sm) {
                ProgressView().tint(.white)
                // Its line is there from the start, so the mark doesn't jump when it fills.
                Text(retryMessage ?? " ").textStyle(.caption)
            }
            .padding(.top, Spacing.xl)
        }
        .multilineTextAlignment(.center)
        .onSleeve()
        .padding(Spacing.lg)
        .scrollsWhenTooTall()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { Color.brand.ignoresSafeArea() }
    }
}
#endif
