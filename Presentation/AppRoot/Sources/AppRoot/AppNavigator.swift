//
//  AppNavigator.swift
//  AppRoot
//

import Analytics
import AppUseCases
import Login
import Onboarding
import Composition
import CoreApp
import Foundation
import Models
import Observation
import OSLog
import Splash

/// What the app shows at its top level: the splash, the onboarding, the player picker or the tabs,
/// with the analytics consent alert and the login sheet over them. Owns the one
/// subscription to the login state and mirrors it into `SessionManager`.
@Observable
public final class AppNavigator: ViewModel {
    public struct State: Encodable, Equatable {
        public enum Phase: String, Encodable { case splash, onboarding, playerPicker, tabs }
        public var phase = Phase.splash
        public var isShowingSplash = true
        /// A first launch: a guest goes from the splash to the onboarding.
        public var needsOnboarding: Bool
        public var isOnboarding = false
        public var isLoggedIn = false
        public var hasPlayer: Bool
        /// The signed-in user analytics and crash reports are attributed to.
        public var userId: String?
        public var isAskingAnalyticsConsent: Bool
        public var analyticsConsent: Bool?
        /// Why the login sheet is up, or nil while it is down.
        public var loginPrompt: LoginPromptReason?
    }

    public enum Action {
        case allowAnalytics
        case denyAnalytics
        /// The login sheet's close, or the sheet swiped down.
        case dismissLoginPrompt
    }

    enum Message {
        case viewAction(Action)
        case initialLoginStatus(Bool)
        case loginStateChanged(Bool)
        case splashFinished
        case onboardingNeeded
        case onboardingFinished
        case userLoaded(userId: String?)
        case playerChanged(hasPlayer: Bool)
        case loginRequested(LoginPromptReason)
        case consentChanged(Bool?)
    }

    public internal(set) var state: State
    /// ponytail: always set — made in `init` once `self` exists; replaced on every new launch.
    public private(set) var splash: SplashViewModel!
    /// The tabs and their stacks; they live as long as the app, so a tab never loses its screens.
    public private(set) var tabs: TabNavigator!
    /// The sign-in prompt's screen while it is up.
    public private(set) var loginPrompt: LoginPromptViewModel?
    /// The onboarding player picker while the user has no player.
    public private(set) var playerPicker: MusicPlayerPickerViewModel?
    /// The first-run onboarding while it is up.
    public private(set) var onboarding: OnboardingViewModel?
    /// ponytail: handles of the long-lived observations (M5); they end with the navigator.
    @ObservationIgnored private var observations: [Task<Void, Never>] = []

    private let getApp: any GetAppUseCaseProtocol
    private let session: SessionManager
    private let analytics: AnalyticsManager
    private let crashLogger: CrashLogger
    private var screens: Screens
    private let userDefaults: UserDefaultsManager
    private let makeSplash: (_ onNeedsOnboarding: (() -> Void)?, _ onFinish: @escaping () -> Void) -> SplashViewModel

    init(getApp: any GetAppUseCaseProtocol, session: SessionManager, players: MusicPlayerManager, screens: Screens,
         analytics: AnalyticsManager, crashLogger: CrashLogger, userDefaults: UserDefaultsManager,
         makeSplash: @escaping (_ onNeedsOnboarding: (() -> Void)?, _ onFinish: @escaping () -> Void) -> SplashViewModel) {
        self.getApp = getApp
        self.session = session
        self.analytics = analytics
        self.crashLogger = crashLogger
        self.userDefaults = userDefaults
        self.makeSplash = makeSplash
        self.screens = screens
        // Whoever answered the consent question was in the app before there was an onboarding.
        state = State(needsOnboarding: !userDefaults.hasFinishedOnboarding && analytics.consent == nil,
                      hasPlayer: players.current != nil, isAskingAnalyticsConsent: analytics.consent == nil,
                      analyticsConsent: analytics.consent)
        // Every screen asks this navigator for the sign-in prompt, through `Screens`.
        self.screens.requestLogin = { [weak self] in self?.requestLogin($0) }
        tabs = TabNavigator(getApp: getApp, session: session, screens: self.screens, analytics: analytics)
        startSplash(needsOnboarding: state.needsOnboarding)
        observations = [
            Task { [weak self, getApp] in
                let isLoggedIn = await getApp.isUserLoggedIn()
                self?.send(message: .initialLoginStatus(isLoggedIn))
                for await isLoggedIn in getApp.observeLoginState() {
                    self?.send(message: .loginStateChanged(isLoggedIn))
                }
            },
            Task { [weak self] in
                for await hasPlayer in Observations({ players.current != nil }) {
                    self?.send(message: .playerChanged(hasPlayer: hasPlayer))
                }
            },
            Task { [weak self] in
                // Settings changes it too, without going through this navigator.
                for await consent in Observations({ analytics.consent }) {
                    self?.send(message: .consentChanged(consent))
                }
            },
        ]
    }

    public convenience init(graph: Graph) {
        self.init(getApp: graph.getApp, session: graph.session, players: graph.players, screens: Screens(graph: graph),
                  analytics: graph.analytics, crashLogger: .shared, userDefaults: graph.userDefaults) { onNeedsOnboarding, onFinish in
            SplashViewModel(getSplash: graph.getSplash, players: graph.players, analytics: graph.analytics,
                            retryDelay: graph.retryDelay, onNeedsOnboarding: onNeedsOnboarding, onFinish: onFinish)
        }
    }

    isolated deinit {
        observations.forEach { $0.cancel() }
    }

    public func send(action: Action) { send(message: .viewAction(action)) }

    /// Shows the sign-in prompt for `reason`; a signed-in user is not asked.
    func requestLogin(_ reason: LoginPromptReason) { send(message: .loginRequested(reason)) }

    func update(state: inout State, message: Message) {
        switch message {
        case .initialLoginStatus(let isLoggedIn):
            state.isLoggedIn = isLoggedIn
            session.update(isLoggedIn: isLoggedIn)
            Logger.app.debug("Initial user logged in status: \(isLoggedIn)")
        case .loginStateChanged(let isLoggedIn):
            let wasLoggedOut = !state.isLoggedIn
            state.isLoggedIn = isLoggedIn
            session.update(isLoggedIn: isLoggedIn)
            if isLoggedIn {
                state.loginPrompt = nil
                loginPrompt = nil
            } else {
                // Logout or account deletion: stop attributing events to that user.
                state.userId = nil
                analytics.setUserId(nil)
                crashLogger.setUserIdentifier(nil)
            }
            // Not while a splash runs: restoring a lost login row inside it reports a
            // login, and a second splash would check, authorize and fetch all over again.
            if isLoggedIn && wasLoggedOut && !state.isShowingSplash {
                // Also from the onboarding: the splash moves its ratings to the account.
                if state.isOnboarding { endOnboarding(&state) }
                state.isShowingSplash = true
                startSplash()
                Logger.app.debug("User logged in - showing splash screen")
            }
            Logger.app.debug("Login state changed: \(isLoggedIn)")
        case .splashFinished:
            state.isShowingSplash = false
        case .onboardingNeeded:
            state.isShowingSplash = false
            state.isOnboarding = true
        case .onboardingFinished:
            guard state.isOnboarding else { return }
            endOnboarding(&state)
            // The first one stopped before loading anything.
            state.isShowingSplash = true
            startSplash()
        case .userLoaded(let userId):
            guard let userId else {
                Logger.app.debug("No user id to set - browsing as guest")
                return
            }
            state.userId = userId
            identify(userId)
        case .playerChanged(let hasPlayer):
            state.hasPlayer = hasPlayer
        case .consentChanged(let consent):
            state.analyticsConsent = consent
        case .loginRequested(let reason):
            guard !state.isLoggedIn else { return }
            state.loginPrompt = reason
            if loginPrompt?.state.reason != reason {
                loginPrompt = screens.loginPrompt(reason) { [weak self] in self?.send(action: .dismissLoginPrompt) }
            }
        case .viewAction(.allowAnalytics), .viewAction(.denyAnalytics):
            guard state.isAskingAnalyticsConsent else { return }
            let granted = if case .viewAction(.allowAnalytics) = message { true } else { false }
            state.isAskingAnalyticsConsent = false
            state.analyticsConsent = granted
            analytics.setConsent(granted)
            // Identifying at launch was a no-op while analytics was off.
            if granted, let userId = state.userId { identify(userId) }
        case .viewAction(.dismissLoginPrompt):
            state.loginPrompt = nil
            loginPrompt = nil
        }
        let phase: State.Phase = state.isShowingSplash ? .splash
            : state.isOnboarding ? .onboarding
            : state.isLoggedIn && !state.hasPlayer ? .playerPicker : .tabs
        if phase != state.phase && (phase == .tabs || state.phase == .tabs) {
            let tabs = tabs!
            Task { phase == .tabs ? tabs.cameIntoView() : tabs.wentOutOfView() }
        }
        state.phase = phase
        if phase != .onboarding {
            onboarding = nil
        } else if onboarding == nil {
            onboarding = screens.onboarding { [weak self] in self?.send(message: .onboardingFinished) }
        }
        if phase != .playerPicker {
            playerPicker = nil
        } else if playerPicker == nil {
            // The phase follows the player itself, so the pick needs no callback here.
            playerPicker = screens.playerPicker(.onboarding) {}
        }
    }

    private func endOnboarding(_ state: inout State) {
        state.isOnboarding = false
        state.needsOnboarding = false
        userDefaults.hasFinishedOnboarding = true
    }

    /// A new splash, and who the user is for analytics and crash reports.
    private func startSplash(needsOnboarding: Bool = false) {
        let showOnboarding: () -> Void = { [weak self] in self?.send(message: .onboardingNeeded) }
        splash = makeSplash(needsOnboarding ? showOnboarding : nil) { [weak self] in self?.send(message: .splashFinished) }
        Task { [weak self, getApp] in
            var userId: String?
            do {
                if let user = try await getApp.getCurrentUser(), user.isLoggedIn, !user.userId.isEmpty {
                    userId = user.userId
                }
            } catch {
                CrashLogger.log("Cant get current user: \(error)", to: .app)
            }
            self?.send(message: .userLoaded(userId: userId))
        }
    }

    private func identify(_ userId: String) {
        analytics.setUserId(userId)
        crashLogger.setUserIdentifier(userId)
        Logger.app.debug("Set user id for crashlytics and analytics")
    }
}
