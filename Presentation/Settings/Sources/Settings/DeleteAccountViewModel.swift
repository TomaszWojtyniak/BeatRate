//
//  DeleteAccountViewModel.swift
//  Settings
//

import Analytics
import CoreApp
import CryptoKit
import FirebaseService
import Foundation
import Observation
import OSLog
import SplashUseCases

/// The account deletion sheet over settings. Deleting needs a fresh Sign in with Apple: the
/// sheet stays in the view, Core gets its credential or why it failed (as the sign-in prompt).
@Observable
public final class DeleteAccountViewModel: ViewModel {
    public enum Failure: String, Encodable {
        /// Apple did not confirm who this is: try again.
        case verification
        /// Confirmed, but the deletion itself failed.
        case deletion
    }

    public struct State: Encodable, Equatable {
        /// SHA-256 of the nonce, ready before the Apple button shows.
        public var hashedNonce: String?
        public var isDeleting = false
        public var failure: Failure?
    }

    public enum Action {
        /// The Apple button was tapped and its sheet is opening.
        case appleSheetOpened
        case reauthenticated(AppleSignInCredential)
        case reauthFailed(SignInFailure)
        case cancel
    }

    enum Message {
        case viewAction(Action)
        case nonceReady(String)
        case deleted(succeeded: Bool)
    }

    public internal(set) var state = State()
    /// ponytail: the handle of the latest effect (M5), so tests can wait for it.
    @ObservationIgnored var pending: Task<Void, Never>?

    private let getSplash: any GetSplashUseCaseProtocol
    private let analytics: AnalyticsManager
    private let close: () -> Void
    private let onDeleted: () -> Void

    public init(getSplash: any GetSplashUseCaseProtocol, analytics: AnalyticsManager,
                close: @escaping () -> Void, onDeleted: @escaping () -> Void) {
        self.getSplash = getSplash
        self.analytics = analytics
        self.close = close
        self.onDeleted = onDeleted
        pending = Task { [getSplash] in send(message: .nonceReady(Self.sha256(await getSplash.getCurrentNonce()))) }
    }

    public func send(action: Action) { send(message: .viewAction(action)) }

    func update(state: inout State, message: Message) {
        switch message {
        case .nonceReady(let hashed):
            state.hashedNonce = hashed
        case .viewAction(.appleSheetOpened):
            analytics.log(.deleteAccountConfirm)
        case .viewAction(.reauthenticated) where state.isDeleting, .viewAction(.cancel) where state.isDeleting:
            return
        case .viewAction(.reauthenticated(let credential)):
            state.isDeleting = true
            state.failure = nil
            pending = Task { [getSplash, onDeleted] in
                do {
                    try await getSplash.deleteAccount(credential: credential)
                    Logger.settings.info("Account deletion successful")
                    send(message: .deleted(succeeded: true))
                    onDeleted()
                } catch {
                    CrashLogger.report("DeleteAccount", "Account deletion failed: \(error)", to: .settings)
                    send(message: .deleted(succeeded: false))
                }
            }
        case .deleted(let succeeded):
            state.isDeleting = false
            if succeeded {
                analytics.log(.accountDeleted)
            } else {
                state.failure = .deletion
            }
        case .viewAction(.reauthFailed(let failure)):
            // Closing the Apple sheet is a normal outcome: the sheet just stays open.
            state.failure = failure == .canceled ? nil : .verification
        case .viewAction(.cancel):
            pending = Task { [close] in close() }
        }
    }

    static func sha256(_ input: String) -> String {
        SHA256.hash(data: Data(input.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
