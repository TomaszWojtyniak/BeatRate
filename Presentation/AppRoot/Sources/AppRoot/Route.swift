//
//  Route.swift
//  AppRoot
//

import Account
import AlbumDetails
import Analytics
import ArtistDetails
import Home
import Models
import Search

/// A screen on a navigation stack, holding its view model. Compared by identity, so the
/// same album pushed twice is two screens.
nonisolated public enum Route: Hashable {
    case account(AccountViewModel)
    case accountGuest(AccountGuestViewModel)
    case home(HomeViewModel)
    case search(SearchViewModel)
    case sectionGrid(SectionGridViewModel)
    case album(AlbumDetailsViewModel)
    case artist(ArtistDetailsViewModel)

    private var identity: ObjectIdentifier {
        switch self {
        case .account(let viewModel): ObjectIdentifier(viewModel)
        case .accountGuest(let viewModel): ObjectIdentifier(viewModel)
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
        case .account: .screenView(.account)
        case .accountGuest: .screenView(.accountGuest)
        }
    }
}
