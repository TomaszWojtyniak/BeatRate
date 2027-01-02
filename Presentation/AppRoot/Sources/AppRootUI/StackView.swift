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
    @State private var pops = PopWatch()
    /// Counts the refused writes. Changing it makes SwiftUI read Core's path again.
    @State private var refusals = 0
    @Namespace private var namespace
    @State private var taps: CoverTaps?
    @State private var zoom: CoverZoom<Route>?

    var body: some View {
        let _ = refusals
        NavigationStack(path: Binding(
            get: {
                let path = navigator.state.path
                #if os(macOS)
                pops.arrived.formIntersection(path)
                #endif
                return path
            },
            set: { newPath in
                // SwiftUI writes back the stack it displays when a transition ends. When Core has
                // moved on meanwhile (an agent pushing faster than the animations), that write is
                // stale, and only a person's pop counts.
                guard pops.isPersonal(from: navigator.state.path) else {
                    #if os(iOS)
                    // SwiftUI believes the path it wrote and would leave a blank page. Not at once:
                    // UIKit is still ending the transition, and a push inside it can crash.
                    DispatchQueue.main.async { refusals += 1 }
                    #endif
                    return
                }
                navigator.send(action: .popTo(depth: newPath.count))
            }
        )) {
            screen(navigator.state.root)
                #if os(iOS)
                .background { ArrivalReporter { pops.controller = $0.navigationController } }
                #endif
                .navigationDestination(for: Route.self) { route in
                    screen(route)
                        #if os(macOS)
                        .background { ArrivalReporter { _ in pops.arrived.insert(route) } }
                        #endif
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

/// Tells a person's pop from SwiftUI's own writes. A plain class on purpose: it is written
/// during view updates and must never trigger one.
private final class PopWatch {
    #if os(macOS)
    /// The pushed screens that have finished coming in.
    var arrived: Set<Route> = []

    /// A person always pops from the screen in front of them, so it has finished coming in.
    func isPersonal(from path: [Route]) -> Bool { path.last.map(arrived.contains) ?? false }
    #else
    weak var controller: UINavigationController?

    /// UIKit is taking a screen off right now: the one the transition leaves is no longer on
    /// its stack. SwiftUI's own writes come when no transition runs.
    func isPersonal(from path: [Route]) -> Bool {
        guard let controller else { return true }
        guard let leaving = controller.transitionCoordinator?.viewController(forKey: .from) else { return false }
        return !controller.viewControllers.contains(leaving)
    }
    #endif
}

/// Runs `action` when its screen has finished coming in: the system's `viewDidAppear`. SwiftUI's
/// `onAppear` comes at the start of the push.
private struct ArrivalReporter {
    let action: (Controller) -> Void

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
        var action: (Controller) -> Void = { _ in }

        override func loadView() { view = NSView() }

        override func viewDidAppear() {
            super.viewDidAppear()
            action(self)
        }
    }
}
#else
extension ArrivalReporter: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { makeController() }
    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController {
        var action: (Controller) -> Void = { _ in }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            action(self)
        }
    }
}
#endif
#endif
