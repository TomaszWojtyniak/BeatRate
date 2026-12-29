//
//  SettingsViewModel.swift
//  Settings
//

import Analytics
import CoreApp
import Models
import Observation
import OSLog
import SettingUseCases
import SplashUseCases

/// The settings sheet: the main player, the Spotify notice and analytics consent for everyone;
/// logout and account deletion for a signed-in user. Logout asks first: Core shows the alert
/// and its Confirm comes back through `logoutConfirmed()` (decision 3).
@Observable
public final class SettingsViewModel: ViewModel {
    public struct State: Encodable, Equatable {
        /// As when the sheet opened: signing in or out closes it.
        public let isLoggedIn: Bool
        public var player: MusicPlayer?
        public var analyticsEnabled: Bool
        /// A Spotify connection that needs signing in again: the note under the player.
        public var spotifyExpired = false
        public var isLoggingOut = false
    }

    public enum Action {
        case setAnalytics(Bool)
        case changePlayer
        case logout
        case deleteAccount
        case close
    }

    enum Message {
        case viewAction(Action)
        case logoutConfirmed
        case loggedOut(succeeded: Bool)
        case playerChanged(MusicPlayer?)
        case spotifyChecked(expired: Bool)
    }

    public internal(set) var state: State
    /// ponytail: the handle of the latest effect (M5), so tests can wait for it.
    @ObservationIgnored var pending: Task<Void, Never>?

    private let getSplash: any GetSplashUseCaseProtocol
    private let getSettings: any GetSettingsUseCaseProtocol
    private let analytics: AnalyticsManager
    private let present: (AppSheet) -> Void
    private let ask: (AppAlert) -> Void
    private let close: () -> Void

    public init(isLoggedIn: Bool, player: MusicPlayer?, getSplash: any GetSplashUseCaseProtocol,
                getSettings: any GetSettingsUseCaseProtocol, analytics: AnalyticsManager,
                present: @escaping (AppSheet) -> Void, ask: @escaping (AppAlert) -> Void, close: @escaping () -> Void) {
        state = State(isLoggedIn: isLoggedIn, player: player, analyticsEnabled: analytics.consent == true)
        self.getSplash = getSplash
        self.getSettings = getSettings
        self.analytics = analytics
        self.present = present
        self.ask = ask
        self.close = close
        if isLoggedIn || player == .spotify { checkSpotify() }
    }

    public func send(action: Action) { send(message: .viewAction(action)) }

    /// The logout alert was confirmed. Not an action: only the alert can confirm it.
    public func logoutConfirmed() { send(message: .logoutConfirmed) }

    /// The main player changed (the picker pushed on this sheet): a new one may bring a
    /// Spotify session, so its notice follows.
    public func playerChanged(_ player: MusicPlayer?) { send(message: .playerChanged(player)) }

    func update(state: inout State, message: Message) {
        switch message {
        case .viewAction(.setAnalytics(let enabled)):
            state.analyticsEnabled = enabled
            analytics.setConsent(enabled)
        case .viewAction(.close):
            pending = Task { [close] in close() }
        case .viewAction(.changePlayer):
            pending = Task { [present] in present(.playerPicker) }
        case .viewAction where !state.isLoggedIn, .logoutConfirmed where !state.isLoggedIn:
            // A guest has no account to leave.
            return
        case .viewAction(.deleteAccount):
            pending = Task { [present] in present(.deleteAccount) }
        case .viewAction(.logout):
            analytics.log(.logoutTap)
            pending = Task { [ask] in ask(.logoutConfirm) }
        case .logoutConfirmed where state.isLoggingOut:
            return
        case .logoutConfirmed:
            state.isLoggingOut = true
            pending = Task { [getSplash, close] in
                do {
                    // Also tells the session this was on purpose: no sign-in prompt follows (parity 11).
                    try await getSplash.logout()
                    Logger.settings.info("Logout successful")
                    send(message: .loggedOut(succeeded: true))
                    close()
                } catch {
                    CrashLogger.report("Logout", "Logout failed: \(error)", to: .settings)
                    send(message: .loggedOut(succeeded: false))
                }
            }
        case .loggedOut(let succeeded):
            state.isLoggingOut = false
            if succeeded { analytics.log(.logout) }
        case .playerChanged(let player):
            state.player = player
            checkSpotify()
        case .spotifyChecked(let expired):
            state.spotifyExpired = expired
        }
    }

    /// Only a held Spotify session can have expired. A read that fails reports nothing:
    /// the user does not need to know the network hiccuped.
    private func checkSpotify() {
        pending = Task { [getSplash, getSettings] in
            guard (try? await getSettings.loadSpotifyStatus()) == true else {
                send(message: .spotifyChecked(expired: false))
                return
            }
            switch await getSplash.verifySpotifyConnection() {
            case .needsReauth, .notConnected: send(message: .spotifyChecked(expired: true))
            case .connected, .unavailable, .notAllowlisted: send(message: .spotifyChecked(expired: false))
            }
        }
    }
}
