//
//  SettingsView.swift
//  Settings
//
//  Created by Tomasz Wojtyniak on 23/05/2025.
//

#if os(iOS)
import SwiftUI
import AuthenticationServices
import CoreApp
import CoreUI
import FirebaseService
import Models
import Onboarding
import OnboardingUI
import Settings

public struct SettingsView: View {
    let viewModel: SettingsViewModel
    /// The size class of the window that presents the sheet: a half-height card over
    /// an iPhone, a form sheet over an iPad.
    private let presentedFrom: UserInterfaceSizeClass?
    @Environment(\.presenter) private var presenter

    private static let privacyPolicyUrl = URL(string: "https://www.beatrateapp.com/privacy")!
    private static let termsUrl = URL(string: "https://www.beatrateapp.com/terms")!

    public init(viewModel: SettingsViewModel, presentedFrom sizeClass: UserInterfaceSizeClass? = nil) {
        self.viewModel = viewModel
        self.presentedFrom = sizeClass
    }

    private var state: SettingsViewModel.State { viewModel.state }

    public var body: some View {
        NavigationStack {
            List {
                if state.isLoggedIn {
                    accountSections
                }

                Section {
                    Toggle(String(localized: .settingsPrivacyAnalytics), isOn: Binding(
                        get: { state.analyticsEnabled },
                        set: { viewModel.send(action: .setAnalytics($0)) }
                    ))
                } header: {
                    Text(.settingsPrivacyTitle)
                } footer: {
                    Text(.settingsPrivacyFooter)
                }

                Section {
                    Link(String(localized: .settingsLegalPrivacyPolicy), destination: Self.privacyPolicyUrl)
                    Link(String(localized: .settingsLegalTerms), destination: Self.termsUrl)
                } header: {
                    Text(.settingsLegalTitle)
                }

                if state.isLoggedIn {
                    accountButtons
                }
            }
            .listStyle(.insetGrouped)
            // By item: SwiftUI keeps the picker it pushed while it slides out after a pick.
            .navigationDestination(item: Binding(
                get: {
                    presenter.binding(.playerPicker, over: .settings).wrappedValue
                        ? presenter.model(.playerPicker) as? MusicPlayerPickerViewModel : nil
                },
                set: { if $0 == nil { presenter.dismiss(.playerPicker) } }
            )) { picker in
                MusicPlayerPickerView(viewModel: picker)
            }
            .navigationTitle(String(localized: .settingsNavigationTitle))
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: .settingsDone), systemImage: "checkmark") { viewModel.send(action: .close) }
                }
            }
        }
        .presentationDetents(SheetDetents.detents([.medium, .large], presentedFrom: presentedFrom))
        .presentationDragIndicator(.visible)
        .alert(String(localized: .settingsLogoutConfirmTitle), isPresented: presenter.binding(.logoutConfirm)) {
            Button(String(localized: .settingsCancel), role: .cancel) { presenter.answerAlert(false) }
            Button(String(localized: .settingsLogout), role: .destructive) { presenter.answerAlert(true) }
                .tint(.red)
        }
        .sheet(isPresented: presenter.binding(.deleteAccount, over: .settings)) {
            if let deletion = presenter.model(.deleteAccount) as? DeleteAccountViewModel {
                DeleteAccountSheet(viewModel: deletion)
            }
        }
    }

    @ViewBuilder
    private var accountSections: some View {
        Section {
            Button {
                viewModel.send(action: .changePlayer)
            } label: {
                HStack(spacing: Spacing.sm) {
                    Text(.settingsPlayerLabel)
                        .textStyle(.bodyEmphasis, foreground: .primary)

                    Spacer(minLength: Spacing.xs)

                    Text(state.player?.displayName ?? String(localized: .settingsPlayerNotSet))
                        .foregroundStyle(.secondary)

                    Image(systemName: "chevron.right")
                        .textStyle(.iconRowAccessory, foreground: .tertiary)
                }
            }
        } header: {
            Text(.settingsPlayerTitle)
        } footer: {
            if state.spotifyExpired {
                Text(.settingsPlayerSpotifyExpired)
            }
        }
    }

    @ViewBuilder
    private var accountButtons: some View {
        Section {
            Button(role: .destructive) {
                viewModel.send(action: .logout)
            } label: {
                Text(.settingsLogout)
            }
            .disabled(state.isLoggingOut)
        }

        Section {
            Button(role: .destructive) {
                viewModel.send(action: .deleteAccount)
            } label: {
                Text(.settingsDeleteAccount)
            }
        } footer: {
            Text(.settingsDeleteAccountFooter)
        }
    }
}

private struct DeleteAccountSheet: View {
    let viewModel: DeleteAccountViewModel

    private var state: DeleteAccountViewModel.State { viewModel.state }

    var body: some View {
        VStack(spacing: Spacing.lg) {
            Spacer(minLength: Spacing.xl)

            Image(systemName: "exclamationmark.triangle.fill")
                .textStyle(.iconPlaceholder, color: Color.errorRed)

            Text(.settingsDeleteAccount)
                .textStyle(.title)

            Text(.settingsDeleteAccountMessage)
                .textStyle(.body, color: .secondaryText)
                .multilineTextAlignment(.center)

            if let failure = state.failure {
                Text(failure.message)
                    .textStyle(.caption, color: Color.errorRed)
                    .multilineTextAlignment(.center)
            }

            Spacer()

            if state.isDeleting || state.hashedNonce == nil {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: Size.signInButton, maxHeight: Size.signInButton)
            } else {
                SignInWithAppleButton(.continue, onRequest: { request in
                    viewModel.send(action: .appleSheetOpened)
                    request.requestedScopes = [.fullName, .email]
                    request.nonce = state.hashedNonce
                }, onCompletion: { result in
                    switch result {
                    case .success(let authorization):
                        if let credential = AppleSignInCredential(authorization) {
                            viewModel.send(action: .reauthenticated(credential))
                        } else {
                            viewModel.send(action: .reauthFailed(.authentication))
                        }
                    case .failure(let error):
                        let canceled = (error as? ASAuthorizationError)?.code == .canceled
                        viewModel.send(action: .reauthFailed(canceled ? .canceled : .appleFailed))
                    }
                })
                .signInWithAppleButtonStyle(.black)
                .frame(maxWidth: .infinity, minHeight: Size.signInButton, maxHeight: Size.signInButton)
                .clipShape(RoundedRectangle(cornerRadius: Radius.signInButton, style: .continuous))
            }

            Button(String(localized: .settingsCancel)) { viewModel.send(action: .cancel) }
                .disabled(state.isDeleting)
                .padding(.bottom, Spacing.xs)
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.bottom, Spacing.lg)
        .readableContentWidth()
        // Laid out for a portrait iPhone: in landscape, or with an error or larger
        // text, it scrolls instead of pushing the buttons off screen.
        .scrollsWhenTooTall()
        .presentationDetents([.large])
        .interactiveDismissDisabled(state.isDeleting)
    }
}

private extension DeleteAccountViewModel.Failure {
    var message: String {
        switch self {
        case .verification: String(localized: .settingsDeleteAccountVerifyError)
        case .deletion: String(localized: .settingsDeleteAccountError)
        }
    }
}
#endif
