//
//  LoginPromptViewModel.swift
//  Login
//

import Analytics
import CoreApp
import CryptoKit
import FirebaseService
import Foundation
import LoginUseCases
import Observation
import OSLog

/// The sign-in prompt raised when a guest hits a gated feature. The Apple sheet stays in
/// the view; Core gets its credential or why it failed, signs in, and says what went wrong.
/// On success the session changes and the root closes the prompt.
@Observable
public final class LoginPromptViewModel: ViewModel {
    public struct State: Encodable, Equatable {
        public var reason: LoginPromptReason
        /// SHA-256 of the nonce. Ready before the Apple button shows: the request takes it
        /// synchronously, and a request without it is refused.
        public var hashedNonce: String?
        public var isSigningIn = false
        public var failure: SignInFailure?
    }

    public enum Action {
        case signIn(AppleSignInCredential)
        /// The Apple button was tapped and its sheet is opening.
        case appleSheetOpened
        case sheetFailed(SignInFailure)
        case dismissFailure
        case maybeLater
    }

    enum Message {
        case viewAction(Action)
        case nonceReady(String)
        case signedIn
        case signInFailed(SignInFailure)
    }

    /// What `do SignIn` sends from `./cli`, whose fake auth accepts it (phase 5, decision 1).
    /// A real Firebase rejects it, so in the Debug app it only shows a failure.
    public static let testCredential = AppleSignInCredential(user: "cli-user", identityToken: Data("cli-test-token".utf8),
                                                             authorizationCode: nil, email: nil, fullName: nil)

    public internal(set) var state: State
    /// ponytail: the handle of the latest effect (M5), so tests can wait for it.
    @ObservationIgnored var pending: Task<Void, Never>?

    private let getLogin: any GetLoginUseCaseProtocol
    private let setLogin: any SetLoginUseCaseProtocol
    private let analytics: AnalyticsManager
    private let crashLogger: CrashLogger
    private let onDismiss: () -> Void

    public init(reason: LoginPromptReason, getLogin: any GetLoginUseCaseProtocol, setLogin: any SetLoginUseCaseProtocol,
                analytics: AnalyticsManager, crashLogger: CrashLogger, onDismiss: @escaping () -> Void) {
        state = State(reason: reason)
        self.getLogin = getLogin
        self.setLogin = setLogin
        self.analytics = analytics
        self.crashLogger = crashLogger
        self.onDismiss = onDismiss
        analytics.log(.screenView(.loginPrompt))
        pending = Task { [getLogin] in send(message: .nonceReady(Self.sha256(await getLogin.getCurrentNonce()))) }
    }

    public func send(action: Action) { send(message: .viewAction(action)) }

    func update(state: inout State, message: Message) {
        switch message {
        case .nonceReady(let hashed):
            state.hashedNonce = hashed
        case .viewAction(.appleSheetOpened):
            analytics.log(.signInAppleTap)
        case .viewAction(.signIn(let credential)):
            guard !state.isSigningIn else { return }
            state.isSigningIn = true
            state.failure = nil
            pending = Task { [setLogin, crashLogger] in
                do {
                    _ = try await setLogin.performCompleteLogin(credential: credential)
                    Logger.login.debug("Complete login successful from prompt (Firebase + local storage)")
                    send(message: .signedIn)
                } catch {
                    CrashLogger.log("Login from prompt failed: \(error.localizedDescription)", to: .login)
                    crashLogger.reportToCrashlytics(error: error)
                    send(message: .signInFailed(Self.failure(for: error)))
                }
            }
        case .signedIn:
            state.isSigningIn = false
        case .signInFailed(let failure):
            state.isSigningIn = false
            state.failure = failure
            analytics.log(.loginFailed(errorType: Self.errorType(of: failure)))
        case .viewAction(.sheetFailed(let failure)):
            analytics.log(.loginFailed(errorType: Self.errorType(of: failure)))
            // Closing the Apple sheet is a normal outcome: the guest keeps browsing.
            guard failure != .canceled else { return }
            CrashLogger.log("Login from prompt failed: Apple sheet \(failure.rawValue)", to: .login)
            crashLogger.reportToCrashlytics(error: AppleSheetFailed(failure: failure))
            state.failure = failure
        case .viewAction(.dismissFailure):
            state.failure = nil
        case .viewAction(.maybeLater):
            analytics.log(.loginMaybeLaterTap)
            pending = Task { [onDismiss] in onDismiss() }
        }
    }

    /// What Crashlytics records for a failed Apple sheet; the view has the original error.
    struct AppleSheetFailed: Error {
        let failure: SignInFailure
    }

    private static func failure(for error: any Error) -> SignInFailure {
        switch error as? LoginUseCaseError {
        case .localStorageFailed: .localStorage
        case .authenticationFailed: .authentication
        case nil: .network
        }
    }

    /// The `login_failed` error types analytics has always recorded.
    private static func errorType(of failure: SignInFailure) -> String {
        switch failure {
        case .canceled: "canceled"
        case .localStorage: "local_storage_failed"
        case .authentication: "authentication_failed"
        case .appleUnexpected, .appleIncomplete, .appleFailed, .appleOther: "apple_error"
        case .network: "unknown"
        }
    }

    static func sha256(_ input: String) -> String {
        SHA256.hash(data: Data(input.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
