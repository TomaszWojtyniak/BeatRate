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
        StackNavigator(root: .legacy(LegacyScreen(.search)), screens: harness.screens, analytics: harness.analytics) { focus.routes.append($0) }
    }

    private static let album = Route.legacy(LegacyScreen(.albumById("1")))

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
        stack.push(.legacy(LegacyScreen(.artistOfAlbum(albumId: "1"))))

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

        stack.replaceRoot(.legacy(LegacyScreen(.account)))
        await stack.settled()

        #expect(stack.state.root.kind == .account)
        #expect(stack.state.path.isEmpty)
        #expect(focus.routes == [Self.album])
    }

    @Test func `the same screen pushed twice is two screens`() {
        let route = Route.legacy(LegacyScreen(.albumById("1")))

        #expect(route != Route.legacy(LegacyScreen(.albumById("1"))))
        #expect(Set([route, route, .legacy(LegacyScreen(.albumById("1")))]).count == 2)
    }

    @Test func `two feeds are two screens`() {
        let harness = Harness()
        let feed = harness.screens.home { _ in }

        #expect(feed == feed)
        #expect(feed != harness.screens.home { _ in })
        #expect(Set([feed, feed]).count == 1)
    }

    @Test func `a screen opens what it was tapped on`() async {
        let stack = stack(Focus())

        stack.send(action: .open(.artist(id: "a1")))

        #expect(stack.top.kind == .artist(id: "a1"))
    }

    @Test func `an album tapped in a section's grid is logged with the section and opened`() {
        let stack = stack(Focus())
        let album = AlbumModel(id: "7", appleMusicAlbumData: AppleMusicAlbumData(
            id: "7", title: "T", artist: "A", coverUrl: nil, releaseDate: nil, genre: nil), firebaseAlbumData: nil)
        let section = HomeSection(name: "Nowości", analyticsName: "New Releases", albums: [album])

        stack.send(action: .openAlbumFromGrid(album, section: section))

        #expect(stack.top.kind == .album(album))
        #expect(harness.backend.events == [AnalyticsEvent.albumTap(source: .sectionGrid, albumId: "7", section: "New Releases").name])
    }
}
