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
        case .returning: .promptReturningTitle
        case .onboarding: .promptOnboardingTitle
        }
    }

    private var subtitle: LocalizedStringResource {
        switch reason {
        case .account: .promptAccountSubtitle
        case .rating: .promptRatingSubtitle
        case .returning: .promptReturningSubtitle
        case .onboarding: .promptOnboardingSubtitle
        }
    }

    public var body: some View {
        AdaptiveSplit {
            ScrollView {
                VStack(spacing: Spacing.xl) { header; LoginActions(viewModel: viewModel) }
                    .padding(Spacing.lg)
                    .padding(.top, Spacing.lg)
            }
        } primary: {
            header
        } secondary: {
            LoginActions(viewModel: viewModel)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var header: some View {
        VStack(spacing: Spacing.sm) {
            LogomarkView()
                .foregroundStyle(Color.ink)
            Text(title)
                .textStyle(.title)
                .accessibilityAddTraits(.isHeader)
            Text(subtitle)
                .textStyle(.body, color: .secondary)
        }
        .multilineTextAlignment(.center)
        // Wraps rather than truncates when a short window measures it.
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Sign in with Apple, "Maybe later" and what went wrong: the sheet's and the onboarding's.
public struct LoginActions: View {
    let viewModel: LoginPromptViewModel
    @Environment(\.colorScheme) private var colorScheme

    public init(viewModel: LoginPromptViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(spacing: Spacing.xs) {
            Group {
                if viewModel.state.isSigningIn {
                    ProgressView(String(localized: .promptSigningIn))
                } else if viewModel.state.hashedNonce == nil {
                    ProgressView()
                } else {
                    signInButton
                }
            }
            .frame(maxWidth: .infinity, minHeight: Size.signInButton)

            Button(String(localized: .promptLater)) { viewModel.send(action: .maybeLater) }
                .frame(minHeight: Size.touchTarget)
        }
        .errorAlert(isPresented: Binding(get: { viewModel.state.failure != nil },
                                         set: { if !$0 { viewModel.send(action: .dismissFailure) } }),
                    title: viewModel.state.failure?.title ?? "",
                    message: viewModel.state.failure?.message ?? "")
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
        .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
        .id(colorScheme) // the button keeps the style it was made with
        .frame(height: Size.signInButton)
        .clipShape(.capsule)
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
