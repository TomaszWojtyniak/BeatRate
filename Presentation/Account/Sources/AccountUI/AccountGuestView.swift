//
//  AccountGuestView.swift
//  Account
//

#if !LOGIC_ONLY
import SwiftUI
import Account
import CoreUI
import Settings
import SettingsUI

public struct AccountGuestView: View {
    let viewModel: AccountGuestViewModel

    public init(viewModel: AccountGuestViewModel) {
        self.viewModel = viewModel
    }

    @Environment(\.presenter) private var presenter
    @Environment(\.isRegularWidth) private var isRegularWidth

    public var body: some View {
        AdaptiveSplit {
            ScrollView {
                VStack(spacing: Spacing.xl) { intro; benefits; signInButton }
                    .scenePadding()
            }
        } primary: {
            intro
            signInButton
        } secondary: {
            benefits
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle(String(localized: .accountNavigationTitle))
        .toolbarTitleDisplayMode(.inlineLarge)
        .toolbar {
            SettingsToolbarItem { viewModel.send(action: .openSettings) }
        }
        .sheet(isPresented: presenter.binding(.settings)) {
            if let settings = presenter.model(.settings) as? SettingsViewModel {
                SettingsView(viewModel: settings, overRegularWidth: isRegularWidth)
            }
        }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(.guestTitle)
                .textStyle(.title)
                .accessibilityAddTraits(.isHeader)
            Text(.guestMessage)
                .textStyle(.body, color: .secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var benefits: some View {
        VStack(spacing: Spacing.lg) {
            BenefitRow(systemImage: "star.fill", title: .guestFeatureRatingsTitle, detail: .guestFeatureRatingsMessage)
            BenefitRow(systemImage: "square.stack.fill", title: .guestFeatureLibraryTitle, detail: .guestFeatureLibraryMessage)
            BenefitRow(systemImage: "music.note", title: .guestFeatureConnectTitle, detail: .guestFeatureConnectMessage)
        }
    }

    private var signInButton: some View {
        Button { viewModel.send(action: .signIn) } label: {
            Text(.guestSignIn)
                .textStyle(.headline, color: .white)
                .frame(maxWidth: .infinity)
        }
        .mainButton()
    }
}
#endif
