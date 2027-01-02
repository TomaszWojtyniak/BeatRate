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
    @State private var arrived = Arrived()
    @Namespace private var namespace
    @State private var taps: CoverTaps?
    @State private var zoom: CoverZoom<Route>?

    var body: some View {
        NavigationStack(path: Binding(
            get: {
                let path = navigator.state.path
                arrived.routes.formIntersection(path)
                return path
            },
            set: { newPath in
                // SwiftUI writes back the stack it displays when a transition ends. When Core has
                // moved on meanwhile (an agent pushing faster than the animations), that write is
                // stale. A person always pops from the screen in front of them, so a write is
                // theirs only if the top screen has finished coming in.
                guard let top = navigator.state.path.last, arrived.routes.contains(top) else { return }
                navigator.send(action: .popTo(depth: newPath.count))
            }
        )) {
            screen(navigator.state.root)
                .navigationDestination(for: Route.self) { route in
                    screen(route)
                        .background { ArrivalReporter { arrived.routes.insert(route) } }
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

/// The pushed screens that have finished coming in. A plain class on purpose: it is written
/// during view updates and must never trigger one.
private final class Arrived {
    var routes: Set<Route> = []
}

/// Runs `action` when the push that brings its screen in has ended: the system's `viewDidAppear`.
/// SwiftUI's `onAppear` comes at the push's start, before the stale write of the transition it
/// replaced. A back tap or swipe during the push ends it first, so that pop still counts.
private struct ArrivalReporter {
    let action: () -> Void

    private func makeController() -> Controller {
        let controller = Controller()
        controller.action = action
        return controller
    }
}

#if os(macOS)
extension ArrivalReporter: NSViewControllerRepresentable {
    func makeNSViewController(context: Context) -> Controller { makeController() }
    func updateNSViewController(_ controller: Controller, context: Context) {}

    final class Controller: NSViewController {
        var action: () -> Void = {}

        override func loadView() { view = NSView() }

        override func viewDidAppear() {
            super.viewDidAppear()
            action()
        }
    }
}
#else
extension ArrivalReporter: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { makeController() }
    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController {
        var action: () -> Void = {}

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            action()
        }
    }
}
#endif
#endif
