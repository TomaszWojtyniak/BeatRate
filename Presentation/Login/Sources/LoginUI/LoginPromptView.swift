//
//  LoginPromptView.swift
//  Login
//

#if !LOGIC_ONLY
import SwiftUI
import AuthenticationServices
import CoreApp
import CoreUI
import FirebaseService
import Login

/// Sheet-sized sign-in / sign-up prompt raised when a guest hits a gated feature.
///
/// Sign in with Apple covers both signing in and creating an account, so one button
/// serves both.
///
/// Dismissal on success is implicit: signing in changes the session, and the root closes
/// this sheet. The view only turns the Apple sheet's result into an action.
public struct LoginPromptView: View {
    /// Drops the wordmark below the sheet's top chrome. A one-off offset for this
    /// screen, so it stays local rather than joining the shared `Spacing` scale.
    private let headerTopInset: CGFloat = 100

    let viewModel: LoginPromptViewModel

    public init(viewModel: LoginPromptViewModel) {
        self.viewModel = viewModel
    }

    private var reason: LoginPromptReason { viewModel.state.reason }

    // `LocalizedStringResource`, not `String` — `Text(someString)` binds the verbatim
    // initializer and would ship these permanently in English no matter what the
    // string catalog contains.
    private var title: LocalizedStringResource {
        switch reason {
        case .account: .promptAccountTitle
        case .rating: .promptRatingTitle
        }
    }

    private var subtitle: LocalizedStringResource {
        switch reason {
        case .account: .promptAccountSubtitle
        case .rating: .promptRatingSubtitle
        }
    }

    public var body: some View {
        AdaptiveSplit {
            VStack(spacing: 0) {
                header
                    .padding(.top, headerTopInset)
                Spacer(minLength: Spacing.xl)
                actions
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.lg)
            .readableContentWidth()
            .scrollsWhenTooTall()
        } primary: {
            header
        } secondary: {
            actions
        }
        .errorAlert(isPresented: Binding(get: { viewModel.state.failure != nil },
                                         set: { if !$0 { viewModel.send(action: .dismissFailure) } }),
                    title: viewModel.state.failure?.title ?? "",
                    message: viewModel.state.failure?.message ?? "")
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.backgroundGradient)
        .presentationDetents([.large])
    }

    private var header: some View {
        VStack(spacing: 0) {
            WordmarkView()
                .frame(maxWidth: Size.wordmark)

            // Wraps rather than truncates when a short window measures it.
            Text(title)
                .textStyle(.title, color: .primaryTextOnDark)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Spacing.lg)

            Text(subtitle)
                .textStyle(.body, color: .secondaryTextOnDark)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Spacing.md)
                .padding(.top, Spacing.sm)
        }
    }

    @ViewBuilder
    private var actions: some View {
        VStack(spacing: 0) {
            if viewModel.state.isSigningIn {
                VStack(spacing: Spacing.md) {
                    ProgressView()
                        .scaleEffect(1.5)
                        .tint(.white)
                    Text(.promptSigningIn)
                        .textStyle(.body, color: .primaryTextOnDark)
                }
                .frame(maxWidth: .infinity, minHeight: Size.signInButton, maxHeight: Size.signInButton)
                .padding(Spacing.md)
            } else if viewModel.state.hashedNonce == nil {
                ProgressView()
                    .tint(.white)
                    .frame(maxWidth: .infinity, minHeight: Size.signInButton, maxHeight: Size.signInButton)
            } else {
                signInButton
            }

            Button {
                viewModel.send(action: .maybeLater)
            } label: {
                Text(.promptLater)
                    .textStyle(.bodyEmphasis, color: .secondaryTextOnDark)
                    .padding(.vertical, Spacing.sm)
            }
            .buttonStyle(.plain)
            .padding(.top, Spacing.xs)
        }
    }

    private var signInButton: some View {
        SignInWithAppleButton(onRequest: { request in
            viewModel.send(action: .appleSheetOpened)
            request.requestedScopes = [.fullName, .email]
            request.nonce = viewModel.state.hashedNonce
        }, onCompletion: { result in
            switch result {
            case .success(let authorization):
                if let credential = AppleSignInCredential(authorization) {
                    viewModel.send(action: .signIn(credential))
                } else {
                    viewModel.send(action: .sheetFailed(.authentication))
                }
            case .failure(let error):
                viewModel.send(action: .sheetFailed(SignInFailure(error)))
            }
        })
        .signInWithAppleButtonStyle(.white)
        .frame(maxWidth: .infinity, minHeight: Size.signInButton, maxHeight: Size.signInButton)
        .clipShape(RoundedRectangle(cornerRadius: Radius.signInButton, style: .continuous))
    }
}

extension LoginPromptViewModel: Identifiable {}

public extension SignInFailure {
    /// What the Apple sheet's error means.
    init(_ error: any Error) {
        guard let error = error as? ASAuthorizationError else { self = .network; return }
        switch error.code {
        case .canceled: self = .canceled
        case .unknown: self = .appleUnexpected
        case .notHandled: self = .appleIncomplete
        case .failed: self = .appleFailed
        default: self = .appleOther
        }
    }

    var title: String {
        switch self {
        case .localStorage: String(localized: .errorStorageTitle)
        case .authentication: String(localized: .errorAuthTitle)
        case .appleFailed, .network: String(localized: .errorSignInFailedTitle)
        case .canceled, .appleUnexpected, .appleIncomplete, .appleOther: String(localized: .errorSignInTitle)
        }
    }

    var message: String {
        switch self {
        case .localStorage: String(localized: .errorStorageMessage)
        case .authentication: String(localized: .errorAuthMessage)
        case .appleUnexpected: String(localized: .errorUnexpectedMessage)
        case .appleIncomplete: String(localized: .errorIncompleteMessage)
        case .appleFailed: String(localized: .errorAppleMessage)
        case .canceled, .appleOther: String(localized: .errorUnknownMessage)
        case .network: String(localized: .errorNetworkMessage)
        }
    }
}
#endif
