//
//  FavoritesShareViewModel.swift
//  Account
//

import Analytics
import Models
import Observation

/// The share card of the four favorites. The image is rendered and shared by the view.
@Observable
public final class FavoritesShareViewModel {
    public struct State: Encodable, Equatable {
        public let name: String
        public let albums: [AlbumModel]
    }

    public enum Action {
        case shareImage
        case close
    }

    public let state: State
    /// ponytail: the handle of the latest effect (M5), so tests can wait for it.
    @ObservationIgnored var pending: Task<Void, Never>?

    private let analytics: AnalyticsManager
    private let close: () -> Void

    public init(profile: FirebaseUserProfile?, albums: [AlbumModel], analytics: AnalyticsManager,
                close: @escaping () -> Void) {
        state = State(name: AccountViewModel.fullName(of: profile) ?? "", albums: albums)
        self.analytics = analytics
        self.close = close
    }

    public func send(action: Action) {
        switch action {
        case .shareImage: analytics.log(.favoritesShareImageTap)
        case .close: pending = Task { [close] in close() }
        }
    }
}
