//
//  Presentation.swift
//  CoreApp
//

/// A sheet over the tabs. Core decides whether it is up (`TabNavigator`); the screen that
/// opened it still draws what is in it. Here, below every screen, so screens can name one.
nonisolated public enum AppSheet: String, Encodable, Sendable, CaseIterable, Identifiable {
    case settings
    /// Pushed on the settings sheet's own stack.
    case playerPicker
    /// Over settings.
    case deleteAccount
    case editProfile
    /// From the account, or over the profile editor.
    case favoritesManager
    /// Full screen, not a sheet: closing it uncovers the account.
    case favoritesShare

    public var id: Self { self }
}

/// A confirmation alert over the tabs; what Confirm does is registered by the screen.
nonisolated public enum AppAlert: String, Encodable, Sendable {
    case logoutConfirm
    case clearRecents
}

/// Why a Sign in with Apple attempt did not sign in, as a meaning: the view words it.
/// Shared by the sign-in prompt and the account deletion's re-authentication.
nonisolated public enum SignInFailure: String, Encodable, Decodable, Sendable, CaseIterable {
    /// The user closed the Apple sheet: not an error.
    case canceled
    /// Our side could not sign in with the Apple credential.
    case authentication
    /// Signed in, but the account could not be stored on this device.
    case localStorage
    /// The Apple sheet failed: unknown, not handled, failed, or another code.
    case appleUnexpected, appleIncomplete, appleFailed, appleOther
    /// Anything else, most often the network.
    case network
}
