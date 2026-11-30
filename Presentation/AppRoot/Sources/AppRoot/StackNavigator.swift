//
//  StackNavigator.swift
//  AppRoot
//

import Analytics
import Models
import Observation

/// One tab's screens. Pushing a screen is a state change, so the CLI walks the app
/// without a single view. Adapted from ReflexArchitecture_iOS @ befa64a.
@Observable
public final class StackNavigator: ViewModel {
    public struct State {
        public var root: Route
        public var path: [Route] = []
    }

    public enum Action {
        case goBack
        case popTo(depth: Int)  // SwiftUI's path binding, when the user swipes back
        /// A legacy screen opens another one: the album, artist or section grid it was tapped on.
        case open(LegacyScreen.Kind)
        /// An album tapped in a section's grid. The grid is drawn by the stack itself, so the tap
        /// is logged here rather than by a screen's data model.
        case openAlbumFromGrid(AlbumModel, section: HomeSection)
    }

    enum Message {
        case viewAction(Action)
        case push(Route)
        case replaceRoot(Route)
    }

    public internal(set) var state: State
    /// ponytail: the handle of the latest effect (M5), so tests can wait for it.
    @ObservationIgnored var pending: Task<Void, Never>?
    private let analytics: AnalyticsManager
    private let onFocus: (Route) -> Void

    /// - Parameter onFocus: told about the screen that came on top; runs after `update`.
    init(root: Route, analytics: AnalyticsManager, onFocus: @escaping (Route) -> Void) {
        state = State(root: root)
        self.analytics = analytics
        self.onFocus = onFocus
    }

    /// The screen on top: the last pushed one, or the first screen.
    public var top: Route { state.path.last ?? state.root }

    public func send(action: Action) { send(message: .viewAction(action)) }

    func push(_ route: Route) { send(message: .push(route)) }

    /// Signed in or out: the account tab starts over on its other first screen.
    func replaceRoot(_ route: Route) { send(message: .replaceRoot(route)) }

    /// Tells the parent which screen is on top, as when the tab comes into view.
    func focus() {
        let top = top
        pending = Task { [onFocus] in onFocus(top) }
    }

    func update(state: inout State, message: Message) {
        switch message {
        case .push(let route):
            state.path.append(route)
        case .viewAction(.open(let kind)):
            state.path.append(.legacy(LegacyScreen(kind)))
        case .viewAction(.openAlbumFromGrid(let album, let section)):
            analytics.log(.albumTap(source: .sectionGrid, albumId: album.id, section: section.analyticsName))
            state.path.append(.legacy(LegacyScreen(.album(album))))
        case .viewAction(.goBack):
            guard !state.path.isEmpty else { return }
            state.path.removeLast()
        case .viewAction(.popTo(let depth)):
            guard (0..<state.path.count).contains(depth) else { return }
            state.path.removeLast(state.path.count - depth)
        case .replaceRoot(let route):
            state.root = route
            state.path = []
            return
        }
        let top = state.path.last ?? state.root
        pending = Task { [onFocus] in onFocus(top) }
    }
}
