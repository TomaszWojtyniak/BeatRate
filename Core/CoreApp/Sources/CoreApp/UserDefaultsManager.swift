//
//  UserDefaultsManager.swift
//  CoreApp
//

import Foundation
import Models

public nonisolated final class UserDefaultsManager: Sendable {

    /// `nonisolated(unsafe)` is sound here on two grounds: `UserDefaults` is documented
    /// thread-safe, and this property is set once during `init` and never reassigned —
    /// only its underlying read/write methods are invoked, which the system synchronises.
    nonisolated(unsafe) private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private func mainMusicPlayerKey(for userId: String) -> String {
        "mainMusicPlayer.\(userId)"
    }

    public func mainMusicPlayer(for userId: String) -> MusicPlayer? {
        guard let raw = defaults.string(forKey: mainMusicPlayerKey(for: userId)) else { return nil }
        return MusicPlayer(rawValue: raw)
    }

    public func setMainMusicPlayer(_ player: MusicPlayer, for userId: String) {
        defaults.set(player.rawValue, forKey: mainMusicPlayerKey(for: userId))
    }

    public func removeMainMusicPlayer(for userId: String) {
        defaults.removeObject(forKey: mainMusicPlayerKey(for: userId))
    }

    // MARK: - Before an account

    /// Stands in for a user id while nobody is signed in, so a guest's player is kept too.
    public static let guestId = "guest"

    /// Whether the first-run onboarding was finished or skipped on this device.
    public var hasFinishedOnboarding: Bool {
        get { defaults.bool(forKey: "hasFinishedOnboarding") }
        set { defaults.set(newValue, forKey: "hasFinishedOnboarding") }
    }

    /// What a guest rated, newest first. Here and not in SwiftData: that store is a cache,
    /// rebuilt when it will not open, and these ratings exist nowhere else until sign-in.
    public var guestRatings: [GuestRating] {
        get {
            guard let data = defaults.data(forKey: "guestRatings") else { return [] }
            return (try? JSONDecoder().decode([GuestRating].self, from: data)) ?? []
        }
        set { defaults.set(try? JSONEncoder().encode(newValue), forKey: "guestRatings") }
    }
}
