//
//  AccountGuestView.swift
//  Account
//

#if os(iOS)
import SwiftUI
import Account
import CoreUI
import Analytics
import Settings
import SettingsUI

public struct AccountGuestView: View {
    let viewModel: AccountGuestViewModel

    public init(viewModel: AccountGuestViewModel) {
        self.viewModel = viewModel
    }
    @Environment(\.presenter) private var presenter
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private let benefits: [(icon: String, title: String, detail: String)] = [
        ("star.fill",
         String(localized: .guestFeatureRatingsTitle),
         String(localized: .guestFeatureRatingsMessage)),
        ("square.grid.2x2.fill",
         String(localized: .guestFeatureLibraryTitle),
         String(localized: .guestFeatureLibraryMessage)),
        ("music.pages.fill",
         String(localized: .guestFeatureConnectTitle),
         String(localized: .guestFeatureConnectMessage))
    ]

    public var body: some View {
        AdaptiveSplit {
            VStack(spacing: Spacing.lg) {
                Spacer()
                intro
                benefitsCard
                signInButton
                Spacer()
            }
            .padding(.horizontal, Spacing.lg)
            .readableContentWidth()
            .scrollsWhenTooTall()
        } primary: {
            intro
            signInButton
        } secondary: {
            benefitsCard
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .meshBackground()
        .navigationTitle(String(localized: .accountNavigationTitle))
        .toolbarTitleDisplayMode(.inlineLarge)
        .toolbar {
            ToolbarItem {
                Button(String(localized: .accountSettings), systemImage: "gear") {
                    viewModel.send(action: .openSettings)
                }
            }
        }
        .sheet(isPresented: presenter.binding(.settings)) {
            if let settings = presenter.model(.settings) as? SettingsViewModel {
                SettingsView(viewModel: settings, presentedFrom: horizontalSizeClass)
            }
        }
    }

    private var intro: some View {
        VStack(spacing: Spacing.sm) {
            Image(systemName: "person.crop.circle")
                .resizable()
                .scaledToFit()
                .frame(width: Size.avatar, height: Size.avatar)
                .foregroundStyle(Color.accentPrimary)
                .appShadow(.accentGlow)

            Text(.guestTitle)
                .textStyle(.titleSection)
                .padding(.top, Spacing.xs)

            Text(.guestMessage)
                .textStyle(.body, color: .secondaryText)
                .multilineTextAlignment(.center)
        }
    }

    private var benefitsCard: some View {
        VStack(spacing: Spacing.md) {
            ForEach(benefits, id: \.title) { benefit in
                benefitRow(benefit)
            }
        }
        .padding(Spacing.lg)
        .roundedMaterialBackground()
    }

    private var signInButton: some View {
        Button {
            viewModel.send(action: .signIn)
        } label: {
            Text(.guestSignIn)
                .textStyle(.bodyEmphasis, color: .primaryTextOnDark)
                .padding(.horizontal, Spacing.lg)
                .padding(.vertical, Spacing.xs)
                .background(Capsule().fill(Color.accentPrimaryGradient))
                .appShadow(.accentGlow)
        }
        .buttonStyle(.plain)
    }

    private func benefitRow(_ benefit: (icon: String, title: String, detail: String)) -> some View {
        HStack(spacing: Spacing.sm) {
            Image(systemName: benefit.icon)
                .textStyle(.iconAction, color: .accentPrimary)
                .frame(width: Size.touchTarget, height: Size.touchTarget)

            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(benefit.title)
                    .textStyle(.bodyEmphasis)
                Text(benefit.detail)
                    .textStyle(.caption)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#endif
