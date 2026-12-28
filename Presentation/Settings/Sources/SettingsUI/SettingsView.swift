//
//  SettingsView.swift
//  Settings
//
//  Created by Tomasz Wojtyniak on 23/05/2025.
//

#if !LOGIC_ONLY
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
    private let overRegularWidth: Bool
    @Environment(\.presenter) private var presenter

    private static let privacyPolicyUrl = URL(string: "https://www.beatrateapp.com/privacy")!
    private static let termsUrl = URL(string: "https://www.beatrateapp.com/terms")!

    public init(viewModel: SettingsViewModel, overRegularWidth: Bool = false) {
        self.viewModel = viewModel
        self.overRegularWidth = overRegularWidth
    }

    private var state: SettingsViewModel.State { viewModel.state }

    public var body: some View {
        NavigationStack {
            Form {
                if state.isLoggedIn {
                    accountSections
                }

                Section {
                    Toggle(String(localized: .settingsPrivacyAnalytics), isOn: Binding(
                        get: { state.analyticsEnabled },
                        set: { viewModel.send(action: .setAnalytics($0)) }
                    ))
                    .tint(Color.inkFill)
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
            .formStyle(.grouped)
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
                        .tint(Color.inkFill)
                }
            }
        }
        .adaptiveSheet([.medium, .large], overRegularWidth: overRegularWidth)
        .presentationDragIndicator(.visible)
        .alert(String(localized: .settingsLogoutConfirmTitle), isPresented: presenter.binding(.logoutConfirm)) {
            Button(String(localized: .settingsCancel), role: .cancel) { presenter.answerAlert(false) }
            Button(String(localized: .settingsLogout), role: .destructive) { presenter.answerAlert(true) }
                .tint(.red)
        }
        .sheet(isPresented: presenter.binding(.deleteAccount, over: .settings)) {
            if let deletion = presenter.model(.deleteAccount) as? DeleteAccountViewModel {
                DeleteAccountSheet(viewModel: deletion)
                    .adaptiveSheet([.medium, .large], overRegularWidth: overRegularWidth)
            }
        }
    }

    @ViewBuilder
    private var accountSections: some View {
        Section {
            Button {
                viewModel.send(action: .changePlayer)
            } label: {
                HStack(spacing: Spacing.xs) {
                    LabeledContent(String(localized: .settingsPlayerLabel),
                                   value: state.player?.displayName ?? String(localized: .settingsPlayerNotSet))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right")
                        .textStyle(.captionEmphasis, color: .tertiary)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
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
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.sm) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .textStyle(.iconPlaceholder, color: Color.errorRed)
                    .accessibilityHidden(true)
                Text(.settingsDeleteAccount)
                    .textStyle(.title)
                    .accessibilityAddTraits(.isHeader)
                Text(.settingsDeleteAccountMessage)
                    .textStyle(.body, color: .secondary)
                if let failure = state.failure {
                    Text(failure.message).textStyle(.caption, color: Color.errorRed)
                }
                confirmation
                    .frame(maxWidth: .infinity, minHeight: Size.signInButton)
                    .padding(.top, Spacing.md)
                Button(String(localized: .settingsCancel)) { viewModel.send(action: .cancel) }
                    .frame(minHeight: Size.touchTarget)
                    .disabled(state.isDeleting)
            }
            .multilineTextAlignment(.center)
            .padding(Spacing.lg)
            .padding(.top, Spacing.lg)
            .readableContentWidth()
        }
        .interactiveDismissDisabled(state.isDeleting)
    }

    /// Apple asks who is deleting the account.
    @ViewBuilder private var confirmation: some View {
        if state.isDeleting || state.hashedNonce == nil {
            ProgressView()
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
            .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
            .id(colorScheme) // the button keeps the style it was made with
            .frame(height: Size.signInButton)
            .clipShape(.capsule)
        }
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
