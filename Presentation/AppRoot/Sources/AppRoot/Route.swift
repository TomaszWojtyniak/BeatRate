//
//  Route.swift
//  AppRoot
//

import Analytics
import Home
import Models

/// A screen still built the old way, with what it shows. A class: its route is compared by
/// identity. Phase 4 turns each kind into a route holding the screen's view model.
nonisolated public final class LegacyScreen: Sendable {
    public enum Kind: Equatable, Sendable {
        case search, account, accountGuest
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
}

/// A screen on a navigation stack: a view model, or a screen still built the old way.
/// Compared by identity, so the same album pushed twice is two screens.
nonisolated public enum Route: Hashable {
    case legacy(LegacyScreen)
    case home(HomeViewModel)

    /// The legacy screen's kind; nil for a screen that is a view model.
    public var kind: LegacyScreen.Kind? {
        if case .legacy(let screen) = self { screen.kind } else { nil }
    }

    private var identity: ObjectIdentifier {
        switch self {
        case .legacy(let screen): ObjectIdentifier(screen)
        case .home(let viewModel): ObjectIdentifier(viewModel)
        }
    }

    public static func == (lhs: Route, rhs: Route) -> Bool { lhs.identity == rhs.identity }
    public func hash(into hasher: inout Hasher) { hasher.combine(identity) }
}

extension Route {
    /// What analytics records when this screen comes into view (decision 10): the same
    /// event and parameters the screen's own `.onAppear` used to log.
    var screenView: AnalyticsEvent {
        guard case .legacy(let screen) = self else { return .screenView(.home) }
        return switch screen.kind {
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
