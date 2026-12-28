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
        AdaptiveSplit {
            ScrollView {
                VStack(spacing: Spacing.xl) { intro; benefits }
                    .padding(Spacing.lg)
            }
            .safeAreaInset(edge: .bottom) { continueButton.padding(Spacing.lg) }
        } primary: {
            intro
        } secondary: {
            benefits
            continueButton
                .padding(.top, Spacing.md)
        }
        .onSleeve()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { Color.brand.ignoresSafeArea() }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            LogomarkView()
            Text(.libraryAccessTitle)
                .textStyle(.pageTitle)
                .accessibilityAddTraits(.isHeader)
            Text(.libraryAccessMessage).textStyle(.body)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var benefits: some View {
        VStack(spacing: Spacing.lg) {
            BenefitRow(systemImage: "magnifyingglass", title: .libraryAccessBulletSearch, tint: .white)
            BenefitRow(systemImage: "star.fill", title: .libraryAccessBulletRate, tint: .white)
            BenefitRow(systemImage: "music.note", title: .libraryAccessBulletOpen, tint: .white)
        }
    }

    private var continueButton: some View {
        Button(action: onContinue) {
            Text(.libraryAccessContinue)
                .textStyle(.headline, color: Color.brand)
                .frame(maxWidth: .infinity)
        }
        .mainButton(fill: .white)
    }
}

#Preview {
    MusicLibraryPermissionExplainerView(onContinue: {})
}
#endif
