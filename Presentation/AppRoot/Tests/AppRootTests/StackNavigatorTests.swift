import Analytics
import Models
import Testing
@testable import AppRoot

struct StackNavigatorTests {
    private final class Focus {
        var routes: [Route] = []
    }

    private let harness = Harness(consent: true)

    private func stack(_ focus: Focus) -> StackNavigator {
        StackNavigator(root: Harness().screens.route(.artist(id: "2")) { _ in }, screens: harness.screens) { focus.routes.append($0) }
    }

    private static let album = Harness().screens.route(.artist(id: "1")) { _ in }

    @Test func `a push puts the screen on top and focuses it`() async {
        let focus = Focus()
        let stack = stack(focus)

        stack.push(Self.album)
        await stack.settled()

        #expect(stack.state.path == [Self.album])
        #expect(stack.top == Self.album)
        #expect(focus.routes == [Self.album])
    }

    @Test func `going back reveals and focuses the screen below`() async {
        let focus = Focus()
        let stack = stack(focus)
        stack.push(Self.album)

        stack.send(action: .goBack)
        await stack.settled()

        #expect(stack.state.path.isEmpty)
        #expect(focus.routes == [Self.album, stack.state.root])
    }

    @Test func `going back on the first screen changes nothing`() async {
        let focus = Focus()
        let stack = stack(focus)

        stack.send(action: .goBack)
        await stack.settled()

        #expect(stack.state.path.isEmpty)
        #expect(focus.routes.isEmpty)
    }

    @Test(arguments: [-1, 1, 3])
    func `popping to a depth that is not below the top changes nothing`(depth: Int) async {
        let focus = Focus()
        let stack = stack(focus)
        stack.push(Self.album)
        await stack.settled()

        stack.send(action: .popTo(depth: depth))
        await stack.settled()

        #expect(stack.state.path == [Self.album])
        #expect(focus.routes == [Self.album])
    }

    @Test func `popping to the first screen focuses it`() async {
        let focus = Focus()
        let stack = stack(focus)
        stack.push(Self.album)
        stack.push(Harness().screens.route(.artist(id: "2")) { _ in })

        stack.send(action: .popTo(depth: 0))
        await stack.settled()

        #expect(stack.state.path.isEmpty)
        #expect(focus.routes.last == stack.state.root)
    }

    @Test func `a new root clears the path without taking focus`() async {
        let focus = Focus()
        let stack = stack(focus)
        stack.push(Self.album)
        await stack.settled()

        stack.replaceRoot { _ in Harness().screens.route(.artist(id: "1")) { _ in } }
        await stack.settled()

        #expect(stack.state.root.screenName == "artist_details")
        #expect(stack.state.path.isEmpty)
        #expect(focus.routes == [Self.album])
    }

    @Test func `the same screen pushed twice is two screens`() {
        let route = Harness().screens.route(.artist(id: "1")) { _ in }

        #expect(route != Harness().screens.route(.artist(id: "1")) { _ in })
        #expect(Set([route, route, Harness().screens.route(.artist(id: "1")) { _ in }]).count == 2)
    }

    @Test(arguments: ["home", "grid", "album", "artist"])
    func `two screens of a kind are two screens`(kind: String) {
        let screens = Harness().screens
        let make: () -> Route = switch kind {
        case "home": { screens.home { _ in } }
        case "grid": { screens.route(.sectionGrid(HomeSection(name: "New", albums: []), source: .home)) { _ in } }
        case "album": { screens.route(.albumById("1")) { _ in } }
        default: { screens.route(.artist(id: "1")) { _ in } }
        }
        let screen = make()

        #expect(screen == screen)
        #expect(screen != make())
        #expect(Set([screen, screen, make()]).count == 2)
    }

    @Test func `a screen opens what it was tapped on`() async {
        let stack = stack(Focus())

        stack.send(action: .open(.artist(id: "a1")))

        guard case .artist(let artist) = stack.top else { Issue.record("no artist on top"); return }
        #expect(artist.state.source == .artistId("a1"))
    }
}
