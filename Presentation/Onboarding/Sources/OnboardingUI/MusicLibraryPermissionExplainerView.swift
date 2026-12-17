//
//  MusicLibraryPermissionExplainerView.swift
//  Onboarding
//

#if !LOGIC_ONLY
import SwiftUI
import CoreUI

public struct MusicLibraryPermissionExplainerView: View {
    private let onContinue: () -> Void

    public init(onContinue: @escaping () -> Void) {
        self.onContinue = onContinue
    }

    public var body: some View {
        ZStack {
            Color.backgroundGradient
                .ignoresSafeArea()

            AdaptiveSplit {
                VStack(spacing: 0) {
                    Spacer()
                    intro
                    bullets
                        .padding(.top, Spacing.xl)
                    Spacer()
                    continueButton
                        .padding(.bottom, Spacing.xl)
                }
                .readableContentWidth()
                .scrollsWhenTooTall()
            } primary: {
                intro
            } secondary: {
                bullets
                continueButton
            }
        }
    }

    private var intro: some View {
        VStack(spacing: 0) {
            LogomarkView(style: .yellow)

            Text(.libraryAccessTitle)
                .textStyle(.title, color: .primaryTextOnDark)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Spacing.xl)

            Text(.libraryAccessMessage)
                .textStyle(.body, color: .secondaryTextOnDark)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Spacing.lg)
                .padding(.top, Spacing.sm)
        }
    }

    private var bullets: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            MusicLibraryPermissionBullet(
                icon: "magnifyingglass",
                text: String(localized: .libraryAccessBulletSearch)
            )
            MusicLibraryPermissionBullet(
                icon: "star.fill",
                text: String(localized: .libraryAccessBulletRate)
            )
            MusicLibraryPermissionBullet(
                icon: "music.note",
                text: String(localized: .libraryAccessBulletOpen)
            )
        }
        .padding(.horizontal, Spacing.lg)
    }

    private var continueButton: some View {
        Button(action: onContinue) {
            Text(.libraryAccessContinue)
                .textStyle(.bodyEmphasis, color: .primaryTextOnDark)
                .frame(maxWidth: .infinity)
                .frame(height: Size.signInButton)
                .background(Capsule().fill(Color.accentPrimaryGradient))
                .appShadow(.accentGlow)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, Spacing.lg)
    }

}

#Preview {
    MusicLibraryPermissionExplainerView(onContinue: {})
}
#endif
