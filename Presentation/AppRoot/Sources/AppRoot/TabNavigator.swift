//
//  TabNavigator.swift
//  AppRoot
//

import Analytics
import AppUseCases
import CoreApp
import Observation

/// The tabs at the bottom of the screen.
nonisolated public enum MainTab: String, CaseIterable, Encodable, Sendable {
    case home, search, account
}

/// The selected tab and each tab's stack are Core state: the CLI switches tabs without a
/// single view, and SwiftUI shows what Core decided.
@Observable
public final class TabNavigator: ViewModel {
    public struct State: Encodable, Equatable {
        public var selected = MainTab.home
        /// Home and Search are built on Apple Music; Account stays open (App Review 5.1.1(v)).
        public var hasMusicAccess = true
        /// Whether the tabs are on screen: the splash and the player picker cover them.
        public var isInView = false
    }

    public enum Action {
        case selectTab(MainTab)
        /// The app came back to the foreground: access may have changed in Settings.
        case sceneBecameActive
        /// The no-access screen's button; the view opens the URL itself.
        case openSystemSettings
    }

    enum Message {
        case viewAction(Action)
        case cameIntoView
        case wentOutOfView
        case musicAccessChecked(Bool)
        case sessionChanged(isLoggedIn: Bool)
    }

    public internal(set) var state = State()
    /// ponytail: always set — made in `init` once `self` exists.
    public private(set) var home: StackNavigator!
    public private(set) var search: StackNavigator!
    public private(set) var account: StackNavigator!
    /// ponytail: handles of the effects and the session observation (M5).
    @ObservationIgnored var pending: Task<Void, Never>?
    @ObservationIgnored private var observation: Task<Void, Never>?

    private let getApp: any GetAppUseCaseProtocol
    private let session: SessionManager
    private let analytics: AnalyticsManager

    init(getApp: any GetAppUseCaseProtocol, session: SessionManager, analytics: AnalyticsManager) {
        self.getApp = getApp
        self.session = session
        self.analytics = analytics
        home = StackNavigator(root: .legacy(LegacyScreen(.home)), analytics: analytics) { [weak self] in self?.focused($0) }
        search = StackNavigator(root: .legacy(LegacyScreen(.search)), analytics: analytics) { [weak self] in self?.focused($0) }
        account = StackNavigator(root: Self.accountRoot(isLoggedIn: session.isLoggedIn), analytics: analytics) { [weak self] in self?.focused($0) }
        checkMusicAccess()
        observation = Task { [weak self] in
            for await isLoggedIn in Observations({ session.isLoggedIn }) {
                self?.send(message: .sessionChanged(isLoggedIn: isLoggedIn))
            }
        }
    }

    isolated deinit {
        observation?.cancel()
    }

    public func send(action: Action) { send(message: .viewAction(action)) }

    /// The stack of a tab.
    public func stack(for tab: MainTab) -> StackNavigator {
        switch tab {
        case .home: home
        case .search: search
        case .account: account
        }
    }

    /// The tabs came into view: Apple Music access may have changed in the splash's
    /// explainer, and the selected tab's top screen is now on screen.
    func cameIntoView() { send(message: .cameIntoView) }

    /// A splash or the player picker covers the tabs: nothing on them is seen until they return.
    func wentOutOfView() { send(message: .wentOutOfView) }

    func update(state: inout State, message: Message) {
        switch message {
        case .viewAction(.selectTab(let tab)) where tab == state.selected:
            stack(for: tab).send(action: .popTo(depth: 0))   // the selected tab tapped again: back to its first screen
        case .viewAction(.selectTab(let tab)):
            state.selected = tab
            analytics.log(.tabSelected(tab: tab.rawValue))
            let stack = stack(for: tab)
            pending = Task { stack.focus() }
        case .viewAction(.sceneBecameActive):
            checkMusicAccess()
        case .viewAction(.openSystemSettings):
            analytics.log(.openSystemSettingsTap)
        case .cameIntoView:
            state.isInView = true
            checkMusicAccess()
            let stack = stack(for: state.selected)
            pending = Task { stack.focus() }
        case .wentOutOfView:
            state.isInView = false
        case .musicAccessChecked(let granted):
            let cameBack = granted && !state.hasMusicAccess
            state.hasMusicAccess = granted
            // Home and Search appear in place of the no-access screen: they are seen now.
            if cameBack && state.selected != .account {
                let stack = stack(for: state.selected)
                pending = Task { stack.focus() }
            }
        case .sessionChanged(let isLoggedIn):
            let root = Self.accountRoot(isLoggedIn: isLoggedIn)
            guard account.state.root.kind != root.kind else { return }
            account.replaceRoot(root)
            if state.selected == .account {
                let account = account!
                pending = Task { account.focus() }
            }
        }
    }

    private func checkMusicAccess() {
        pending = Task { [getApp] in send(message: .musicAccessChecked(await getApp.hasMusicAccess())) }
    }

    /// A screen came on top of a stack. Runs after `update`, never inside it. Only what is
    /// on screen counts: not under a splash, not behind the no-access screen.
    private func focused(_ route: Route) {
        guard state.isInView, state.hasMusicAccess || state.selected == .account else { return }
        analytics.log(route.screenView)
        if route.kind == .accountGuest {
            session.autoPromptForAccountIfNeeded()
        }
    }

    private static func accountRoot(isLoggedIn: Bool) -> Route {
        .legacy(LegacyScreen(isLoggedIn ? .account : .accountGuest))
    }
}
