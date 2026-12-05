//
//  TabNavigator.swift
//  AppRoot
//

import Account
import Analytics
import AlbumDetails
import AppUseCases
import CoreApp
import Models
import Onboarding
import Search
import Settings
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
        /// Sheets over the tabs, the last one on top.
        public var sheets: [AppSheet] = []
        public var alert: AppAlert?
    }

    public enum Action {
        case selectTab(MainTab)
        /// The app came back to the foreground: access may have changed in Settings.
        case sceneBecameActive
        /// The no-access screen's button; the view opens the URL itself.
        case openSystemSettings
        case present(AppSheet)
        /// A sheet closed by its button or swiped down; the ones over it close with it.
        case dismiss(AppSheet)
        case dismissTopSheet
        case confirmAlert
        case cancelAlert
    }

    enum Message {
        case viewAction(Action)
        case cameIntoView
        case wentOutOfView
        case musicAccessChecked(Bool)
        case sessionChanged(isLoggedIn: Bool)
        case playerChanged(MusicPlayer?)
        case showAlert(AppAlert)
    }

    public internal(set) var state = State()
    /// ponytail: always set — made in `init` once `self` exists.
    public private(set) var home: StackNavigator!
    public private(set) var search: StackNavigator!
    public private(set) var account: StackNavigator!
    /// ponytail: handles of the effects and the session observation (M5).
    @ObservationIgnored var pending: Task<Void, Never>?
    /// The view models of the sheets that are up and have one (phase 5, decision 2).
    private var sheetModels: [AppSheet: AnyObject] = [:]
    @ObservationIgnored private var observation: Task<Void, Never>?
    @ObservationIgnored private var playerObservation: Task<Void, Never>?

    private let getApp: any GetAppUseCaseProtocol
    private let session: SessionManager
    private let screens: Screens
    private let analytics: AnalyticsManager

    init(getApp: any GetAppUseCaseProtocol, session: SessionManager, screens: Screens, analytics: AnalyticsManager) {
        self.screens = screens
        self.getApp = getApp
        self.session = session
        self.analytics = analytics
        home = StackNavigator(screens: screens, onFocus: { [weak self] in self?.focused($0) },
                              root: screens.home)
        search = StackNavigator(screens: screens, onFocus: { [weak self] in self?.focused($0) }) { [weak self] open in
            screens.search(open: open) { self?.ask($0) }
        }
        account = StackNavigator(screens: screens, onFocus: { [weak self] in self?.focused($0) }) { [weak self] open in
            screens.account(isLoggedIn: session.isLoggedIn, open: open) { self?.send(action: .present($0)) }
        }
        checkMusicAccess()
        observation = Task { [weak self] in
            for await isLoggedIn in Observations({ session.isLoggedIn }) {
                self?.send(message: .sessionChanged(isLoggedIn: isLoggedIn))
            }
        }
        // The player is restored after a sign-in (splash or picker) and can change in Settings.
        let players = screens.players
        playerObservation = Task { [weak self] in
            for await player in Observations({ players.current }) {
                self?.send(message: .playerChanged(player))
            }
        }
    }

    isolated deinit {
        observation?.cancel()
        playerObservation?.cancel()
    }

    public func send(action: Action) { send(message: .viewAction(action)) }

    /// The view model behind a sheet that is up, if the sheet has one.
    public func sheetModel(_ sheet: AppSheet) -> AnyObject? { sheetModels[sheet] }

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

    /// A view model asks for an alert; its Confirm goes back to that view model (decision 3).
    /// Ignored while another alert is up.
    func ask(_ alert: AppAlert) {
        guard state.alert == nil else { return }
        send(message: .showAlert(alert))
    }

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
        case .viewAction(.present(let sheet)):
            guard Self.canPresent(sheet, over: state.sheets.last) else { return }
            state.sheets.append(sheet)
            if let screen = sheet.screenView { analytics.log(screen) }
            // A model closes only itself: a save finishing after a swipe-down must not close the
            // same kind of sheet opened again since.
            weak var own: AnyObject?
            let close: () -> Void = { [weak self] in
                guard let self, let own, sheetModels[sheet] === own else { return }
                send(action: .dismiss(sheet))
            }
            let model: AnyObject? = switch sheet {
            case .settings:
                screens.settings(present: { [weak self] in self?.send(action: .present($0)) },
                                 ask: { [weak self] in self?.ask($0) }, close: close)
            case .deleteAccount:
                // Closes the settings it was opened over, not one opened again since.
                screens.deleteAccount(close: close) { [weak self, weak settings = sheetModels[.settings]] in
                    guard let self, let settings, sheetModels[.settings] === settings else { return }
                    send(action: .dismiss(.settings))
                }
            case .playerPicker:
                screens.playerPicker(.change, onChosen: close)
            case .editProfile, .favoritesManager, .favoritesShare:
                if case .account(let account) = account.state.root {
                    screens.accountSheet(sheet, of: account, close: close)
                } else {
                    nil
                }
            }
            own = model
            sheetModels[sheet] = model
        case .viewAction(.dismiss(let sheet)):
            guard let index = state.sheets.firstIndex(of: sheet) else { return }
            for closed in state.sheets[index...] { sheetModels[closed] = nil }
            state.sheets.removeSubrange(index...)
            if sheet == .favoritesShare {
                let stack = stack(for: state.selected)
                pending = Task { stack.focus() }
            }
        case .viewAction(.dismissTopSheet):
            guard let top = state.sheets.last else { return }
            update(state: &state, message: .viewAction(.dismiss(top)))
        case .showAlert(let alert):
            state.alert = alert
        case .viewAction(.confirmAlert):
            guard let alert = state.alert else { return }
            state.alert = nil
            // Confirm goes to the view model that asked, found by the alert's kind (decision 3).
            let search = search.state.root
            let settings = sheetModels[.settings] as? SettingsViewModel
            pending = Task {
                switch alert {
                case .clearRecents: if case .search(let viewModel) = search { viewModel.clearRecentsConfirmed() }
                case .logoutConfirm: settings?.logoutConfirmed()
                }
            }
        case .viewAction(.cancelAlert):
            state.alert = nil
        case .playerChanged(let player):
            let albums = openAlbums
            if !albums.isEmpty {
                Task { for album in albums { album.playerChanged(player) } }
            }
            // The recently listened on the account follow the player too (parity 16).
            if case .account(let account) = account.state.root {
                Task { account.playerChanged(player) }
            }
            // As does Settings, which shows it and the Spotify notice that comes with it.
            if let settings = sheetModels[.settings] as? SettingsViewModel {
                Task { settings.playerChanged(player) }
            }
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
            // Album screens on any tab follow the session: play button, rating prompt (decision 12A).
            let albums = openAlbums
            if !albums.isEmpty {
                Task { for album in albums { album.sessionChanged(isLoggedIn: isLoggedIn) } }
            }
            guard Self.isSignedInRoot(account.state.root) != isLoggedIn else { return }
            // Every sheet and alert hangs off the account screen that is going away;
            // the one that replaces it must not show them again.
            state.sheets = []
            sheetModels = [:]
            state.alert = nil
            let screens = screens
            account.replaceRoot { [weak self] open in
                screens.account(isLoggedIn: isLoggedIn, open: open) { self?.send(action: .present($0)) }
            }
            if state.selected == .account {
                let account = account!
                pending = Task { account.focus() }
            }
        }
    }

    /// The album screens on every tab, the ones under the top too.
    private var openAlbums: [AlbumDetailsViewModel] {
        [home, search, account].flatMap { $0!.routes }.compactMap { route in
            if case .album(let album) = route { album } else { nil }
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
        if case .home(let home) = route {
            home.focused()
        }
        if case .search(let search) = route {
            search.focused()
        }
        if case .account(let account) = route {
            account.focused()
        }
        if case .accountGuest = route, session.claimAccountAutoPrompt() {
            screens.requestLogin(.account)
        }
    }

    private static func isSignedInRoot(_ route: Route) -> Bool {
        if case .account = route { true } else { false }
    }

    /// Where each sheet can open: from the tab, or over the one its screen lives in.
    private static func canPresent(_ sheet: AppSheet, over top: AppSheet?) -> Bool {
        switch sheet {
        case .settings, .editProfile, .favoritesShare: top == nil
        case .playerPicker, .deleteAccount: top == .settings
        case .favoritesManager: top == nil || top == .editProfile
        }
    }
}

private extension AppSheet {
    /// The screen view the sheet's own `.onAppear` used to log. The player picker logs
    /// itself, as it also shows during onboarding.
    var screenView: AnalyticsEvent? {
        switch self {
        case .settings: .screenView(.settings)
        case .playerPicker: nil
        case .deleteAccount: .screenView(.deleteAccount)
        case .editProfile: .screenView(.editProfile)
        case .favoritesManager: .screenView(.favoritesManager)
        case .favoritesShare: .screenView(.favoritesShare)
        }
    }
}
