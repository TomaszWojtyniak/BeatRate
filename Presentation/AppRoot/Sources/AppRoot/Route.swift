//
//  Route.swift
//  AppRoot
//

import Analytics
import Models

/// A screen still built the old way, with what it shows. Compared by identity, so the
/// same album pushed twice is two screens, as a SwiftUI path element must be.
/// Phase 4 turns each kind into a route holding the screen's view model.
nonisolated public final class LegacyScreen: Hashable, Sendable {
    public enum Kind: Equatable, Sendable {
        case home, search, account, accountGuest
        case sectionGrid(HomeSection, source: AnalyticsScreen)
        case album(AlbumModel)
        case albumById(String)
        case artist(id: String)
        case artistOfAlbum(albumId: String)
    }

    public let kind: Kind

    public init(_ kind: Kind) {
        self.kind = kind
    }

    public static func == (lhs: LegacyScreen, rhs: LegacyScreen) -> Bool { lhs === rhs }
    public func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}

/// A screen on a navigation stack.
nonisolated public enum Route: Hashable {
    case legacy(LegacyScreen)

    public var kind: LegacyScreen.Kind {
        switch self {
        case .legacy(let screen): screen.kind
        }
    }
}

extension Route {
    /// What analytics records when this screen comes into view (decision 10): the same
    /// event and parameters the screen's own `.onAppear` used to log.
    var screenView: AnalyticsEvent {
        switch kind {
        case .home: .screenView(.home)
        case .search: .screenView(.search)
        case .account: .screenView(.account)
        case .accountGuest: .screenView(.accountGuest)
        case .sectionGrid(let section, let source):
            .screenView(.sectionGrid, ["section": section.analyticsName, "source": source.rawValue])
        case .album(let album): .screenView(.albumDetails, ["album_id": album.id])
        case .albumById(let id): .screenView(.albumDetails, ["album_id": id])
        case .artist, .artistOfAlbum: .screenView(.artistDetails)
        }
    }
}
