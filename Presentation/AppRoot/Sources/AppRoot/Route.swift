//
//  Route.swift
//  AppRoot
//

import AlbumDetails
import Analytics
import ArtistDetails
import Home
import Models
import Search

/// A screen still built the old way, with what it shows. A class: its route is compared by
/// identity. Phase 4 turns each kind into a route holding the screen's view model.
nonisolated public final class LegacyScreen: Sendable {
    public enum Kind: Equatable, Sendable {
        case account, accountGuest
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
    case search(SearchViewModel)
    case sectionGrid(SectionGridViewModel)
    case album(AlbumDetailsViewModel)
    case artist(ArtistDetailsViewModel)

    /// The legacy screen's kind; nil for a screen that is a view model.
    public var kind: LegacyScreen.Kind? {
        if case .legacy(let screen) = self { screen.kind } else { nil }
    }

    private var identity: ObjectIdentifier {
        switch self {
        case .legacy(let screen): ObjectIdentifier(screen)
        case .home(let viewModel): ObjectIdentifier(viewModel)
        case .search(let viewModel): ObjectIdentifier(viewModel)
        case .sectionGrid(let viewModel): ObjectIdentifier(viewModel)
        case .album(let viewModel): ObjectIdentifier(viewModel)
        case .artist(let viewModel): ObjectIdentifier(viewModel)
        }
    }

    public static func == (lhs: Route, rhs: Route) -> Bool { lhs.identity == rhs.identity }
    public func hash(into hasher: inout Hasher) { hasher.combine(identity) }
}

extension Route {
    /// What analytics records when this screen comes into view (decision 10): the same
    /// event and parameters the screen's own `.onAppear` used to log.
    var screenView: AnalyticsEvent {
        switch self {
        case .home: .screenView(.home)
        case .search: .screenView(.search)
        case .sectionGrid(let grid):
            .screenView(.sectionGrid, ["section": grid.state.analyticsName, "source": grid.state.source.rawValue])
        case .album(let album): .screenView(.albumDetails, ["album_id": album.state.albumId])
        case .artist: .screenView(.artistDetails)
        case .legacy(let screen): screen.kind.screenView
        }
    }
}

private extension LegacyScreen.Kind {
    var screenView: AnalyticsEvent {
        switch self {
        case .account: .screenView(.account)
        case .accountGuest: .screenView(.accountGuest)
        }
    }
}
