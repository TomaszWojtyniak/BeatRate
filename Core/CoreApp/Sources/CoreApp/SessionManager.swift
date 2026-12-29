//
//  SessionManager.swift
//  CoreApp
//

import Foundation
import Analytics
import OSLog

/// Why the login prompt was raised. Drives the sheet's headline copy.
public enum LoginPromptReason: String, Sendable, Encodable, Identifiable {
    /// The guest opened the locked Account tab.
    case account
    /// The guest tried to rate an album.
    case rating
    /// A new install of someone who already has an account, from the welcome screen.
    case returning
    /// The end of the onboarding: an account keeps the ratings just given.
    case onboarding

    /// One sheet per reason, so the sheet keeps its copy while it animates out.
    public var id: Self { self }
}

/// App-wide, synchronously-readable facts about the session: whether the user is
/// signed in, and whether the Account tab may still raise its one sign-in prompt.
/// Showing the prompt belongs to `AppNavigator`; this type knows nothing of sheets.
///
/// - Important: This deliberately does **not** subscribe to
///   `SwiftDataManager.observeLoginState()`. That method hands out a single
///   shared `AsyncStream`, so a second consumer would steal events from
///   `AppNavigator`, which stays the only consumer and pushes changes here via
///   ``update(isLoggedIn:)``.
@Observable
@MainActor
public final class SessionManager {

    /// Last known login state. `false` means guest — the app's default on a
    /// fresh install.
    public private(set) var isLoggedIn: Bool = false

    /// Whether the Account tab's auto-prompt was used up this app session, or
    /// waived by a deliberate logout.
    private var hasAutoPromptedAccount = false

    public init() {}

    /// Mirrors the authoritative login state. Called only from `AppNavigator`.
    ///
    /// A pure mirror: it deliberately infers nothing about *why* the state changed.
    /// Suppressing the Account auto-prompt used to be derived from the true→false
    /// transition here, but on a cold launch with revoked Apple credentials this
    /// raced the splash's `forceLogout()`. Intent arrives explicitly via ``userDidLogout()``.
    public func update(isLoggedIn: Bool) {
        guard self.isLoggedIn != isLoggedIn else { return }
        self.isLoggedIn = isLoggedIn
        Logger.app.debug("Session state: \(isLoggedIn ? "logged in" : "guest")")
    }

    /// Records that the user signed out *on purpose*, so the Account tab doesn't
    /// immediately shove a sign-in sheet back in their face. Call from the logout
    /// action itself, not from the resulting state change.
    public func userDidLogout() {
        hasAutoPromptedAccount = true
    }

    /// `true` the first time a guest opens the Account tab this session, then never
    /// again: re-raising the prompt on every visit would make the tab feel broken.
    public func claimAccountAutoPrompt() -> Bool {
        guard !isLoggedIn, !hasAutoPromptedAccount else { return false }
        hasAutoPromptedAccount = true
        return true
    }
}
