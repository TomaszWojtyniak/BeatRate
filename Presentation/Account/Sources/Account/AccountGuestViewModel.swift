//
//  AccountGuestViewModel.swift
//  Account
//

import Analytics
import CoreApp
import Observation

/// The account tab for a guest: an invitation to sign in, and Settings.
@Observable
public final class AccountGuestViewModel: ViewModel {
    public struct State: Encodable, Equatable {}

    public enum Action {
        case signIn
        case openSettings
    }

    enum Message {
        case viewAction(Action)
    }

    public internal(set) var state = State()
    /// ponytail: the handle of the latest effect (M5), so tests can wait for it.
    @ObservationIgnored var pending: Task<Void, Never>?

    private let analytics: AnalyticsManager
    private let requestLogin: (LoginPromptReason) -> Void
    private let present: (AppSheet) -> Void

    public init(analytics: AnalyticsManager, requestLogin: @escaping (LoginPromptReason) -> Void,
                present: @escaping (AppSheet) -> Void) {
        self.analytics = analytics
        self.requestLogin = requestLogin
        self.present = present
    }

    public func send(action: Action) { send(message: .viewAction(action)) }

    func update(state: inout State, message: Message) {
        switch message {
        case .viewAction(.signIn):
            analytics.log(.guestSignInTap)
            pending = Task { [requestLogin] in requestLogin(.account) }
        case .viewAction(.openSettings):
            pending = Task { [present] in present(.settings) }
        }
    }
}

import IntrospectionKit

extension AccountGuestViewModel: IntrospectionProviding {
    public var introspectionNode: any IntrospectionNode { Node(viewModel: self) }

    private struct Node: IntrospectionNode {
        let viewModel: AccountGuestViewModel
        var name: String { "AccountGuest" }
        var state: any Encodable { viewModel.state }
        var actions: [IntrospectionAction] {
            [
                IntrospectionAction("SignIn") { viewModel.send(action: .signIn) },
                IntrospectionAction("OpenSettings") { viewModel.send(action: .openSettings) },
            ]
        }
    }
}
