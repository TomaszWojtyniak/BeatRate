//
//  StackView.swift
//  AppRootUI
//

#if !LOGIC_ONLY
import AccountUI
import AlbumDetailsUI
import AppRoot
import ArtistDetailsUI
import CoreUI
import Foundation
import HomeUI
import SearchUI
import SwiftUI

/// Navigation state lives in Core. SwiftUI mirrors it and reports swipe-backs; screens never
/// push, they send `open`. Adapted from ReflexArchitecture_iOS @ befa64a (M8).
struct StackView: View {
    let navigator: StackNavigator
    @State private var firstSeen = FirstSeen()
    @Namespace private var namespace
    @State private var taps: CoverTaps?
    @State private var zoom: CoverZoom<Route>?

    var body: some View {
        NavigationStack(path: Binding(
            get: {
                let path = navigator.state.path
                firstSeen.at = path.reduce(into: [:]) { seen, route in seen[route] = firstSeen.at[route] ?? .now }
                return path
            },
            set: { newPath in
                // SwiftUI writes back the stack it displays when a transition ends. When Core has
                // moved on meanwhile (an agent pushing faster than the animations), that write is
                // stale. A person can only pop screens that finished coming in, so a pop that would
                // remove a screen SwiftUI learned about less than 0.5 s ago is ignored.
                // ponytail: time-based; a navigation delegate reporting only interactive pops would be exact.
                let removed = navigator.state.path.dropFirst(newPath.count)
                let settled = removed.allSatisfy { route in
                    firstSeen.at[route].map { Date.now.timeIntervalSince($0) > 0.5 } ?? false
                }
                if settled { navigator.send(action: .popTo(depth: newPath.count)) }
            }
        )) {
            screen(navigator.state.root)
                .navigationDestination(for: Route.self) { route in
                    screen(route)
                        .zoomed(from: zoom?.source(of: route, in: navigator.state.path), in: taps)
                }
        }
        .environment(\.coverTaps, taps)
        .onAppear {
            guard taps == nil else { return }
            let taps = CoverTaps(namespace)
            self.taps = taps
            zoom = CoverZoom(taps)
        }
    }

    @ViewBuilder private func screen(_ route: Route) -> some View {
        switch route {
        case .home(let home): HomeView(viewModel: home)
        case .search(let search): SearchView(viewModel: search)
        case .album(let album): AlbumDetailsView(viewModel: album)
        case .artist(let artist): ArtistDetailsView(viewModel: artist)
        case .sectionGrid(let grid):
            SectionAlbumsGridView(name: grid.state.title.text, albums: grid.state.albums) {
                grid.send(action: .openAlbum(id: $0.id))
            }
        case .account(let account): AccountView(viewModel: account)
        case .accountGuest(let guest): AccountGuestView(viewModel: guest)
        }
    }

}

private extension SectionGridViewModel.State.Title {
    var text: String {
        switch self {
        case .named(let name): name
        case .account(let kind): String(localized: kind.title)
        case .artist(let kind): String(localized: kind.title)
        }
    }
}

/// When SwiftUI first read each route from the binding. A plain class on purpose:
/// it is written during view updates and must never trigger one.
private final class FirstSeen {
    var at: [Route: Date] = [:]
}
#endif
