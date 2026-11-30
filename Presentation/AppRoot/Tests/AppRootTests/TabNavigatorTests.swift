import Analytics
import CoreApp
import IntrospectionKit
import Models
import Testing
@testable import AppRoot

struct TabNavigatorTests {
    @Test func `selecting another tab switches to it and logs it`() {
        let harness = Harness(consent: true)
        let tabs = harness.tabNavigator()

        tabs.send(action: .selectTab(.search))

        #expect(tabs.state.selected == .search)
        #expect(harness.backend.events.contains(AnalyticsEvent.tabSelected(tab: "search").name))
    }

    @Test func `tapping the selected tab again pops its stack to the first screen`() async {
        let tabs = Harness().tabNavigator()
        tabs.home.push(.legacy(LegacyScreen(.albumById("1"))))

        tabs.send(action: .selectTab(.home))

        #expect(tabs.home.state.path.isEmpty)
    }

    @Test func `logging in on the account tab shows the account at once`() async {
        let harness = Harness()
        let tabs = harness.tabNavigator()
        tabs.send(action: .selectTab(.account))

        harness.session.update(isLoggedIn: true)
        await eventually { tabs.account.state.root.kind == .account }

        #expect(tabs.state.selected == .account)
        #expect(IntrospectionSession(root: tabs).handle("ls").hasPrefix("Account\n"))
    }

    @Test func `logging in swaps the account root and clears its path`() async {
        let harness = Harness()
        let tabs = harness.tabNavigator()
        #expect(tabs.account.state.root.kind == .accountGuest)
        tabs.account.push(.legacy(LegacyScreen(.albumById("1"))))

        harness.session.update(isLoggedIn: true)
        await eventually { tabs.account.state.root.kind == .account }

        #expect(tabs.account.state.root.kind == .account)
        #expect(tabs.account.state.path.isEmpty)
    }

    @Test func `a guest focusing the account tab is prompted once per session`() async {
        let harness = Harness(consent: true)
        let tabs = harness.tabNavigator()
        tabs.cameIntoView()

        tabs.send(action: .selectTab(.account))
        await eventually { harness.session.isPresentingLoginPrompt }
        #expect(harness.session.isPresentingLoginPrompt)
        #expect(harness.session.loginPromptReason == .account)
        harness.session.isPresentingLoginPrompt = false

        tabs.send(action: .selectTab(.home))
        tabs.send(action: .selectTab(.account))
        await eventually { harness.backend.screens.filter { $0 == "account_guest" }.count == 2 }

        #expect(harness.backend.screens.filter { $0 == "account_guest" }.count == 2)
        #expect(!harness.session.isPresentingLoginPrompt)
    }

    @Test func `without music access home and search log no screen until access comes`() async {
        let harness = Harness(consent: true)
        harness.app.musicAccess = false
        let tabs = harness.tabNavigator()
        tabs.cameIntoView()
        await eventually { harness.app.musicAccessChecks == 2 }
        tabs.send(action: .selectTab(.search))
        try? await Task.sleep(for: .milliseconds(50))
        #expect(harness.backend.screens.isEmpty)

        harness.app.musicAccess = true
        tabs.send(action: .sceneBecameActive)
        await eventually { !harness.backend.screens.isEmpty }

        #expect(harness.backend.screens == ["search"])
    }

    @Test func `screens are not logged while the tabs are out of view`() async {
        let harness = Harness(consent: true)
        let tabs = harness.tabNavigator()

        tabs.home.send(action: .open(.albumById("1")))
        tabs.send(action: .selectTab(.search))
        try? await Task.sleep(for: .milliseconds(50))
        #expect(harness.backend.screens.isEmpty)

        tabs.cameIntoView()
        await eventually { !harness.backend.screens.isEmpty }
        tabs.wentOutOfView()
        tabs.send(action: .selectTab(.home))
        try? await Task.sleep(for: .milliseconds(50))

        #expect(harness.backend.screens == ["search"])
    }

    @Test func `music access is read at start and again when the scene becomes active`() async {
        let harness = Harness()
        harness.app.musicAccess = false
        let tabs = harness.tabNavigator()
        await eventually { !tabs.state.hasMusicAccess }
        #expect(!tabs.state.hasMusicAccess)

        harness.app.musicAccess = true
        tabs.send(action: .sceneBecameActive)
        await eventually { tabs.state.hasMusicAccess }

        #expect(tabs.state.hasMusicAccess)
        #expect(harness.app.musicAccessChecks == 2)
    }

    @Test func `the node walks the selected tab's stack and lends selectTab and goBack`() async {
        let tabs = Harness().tabNavigator()
        let session = IntrospectionSession(root: tabs)

        #expect(session.handle("ls").hasPrefix("Home\n"))
        #expect(session.handle("ls").hasSuffix("actions OpenAlbum {id}, goBack, selectTab {tab}"))

        #expect(session.handle(#"do OpenAlbum {"id":"1440935467"}"#) == "ok")
        #expect(session.handle("ls").hasPrefix("AlbumDetails\n"))
        #expect(session.handle("ls").contains(#"{"albumId":"1440935467"}"#))

        #expect(session.handle("do OpenArtist") == "ok")
        #expect(session.handle("ls").hasPrefix("ArtistDetails\n"))

        #expect(session.handle("do goBack") == "ok")
        #expect(session.handle("do goBack") == "ok")
        #expect(session.handle("ls").hasPrefix("Home\n"))

        #expect(session.handle(#"do selectTab {"tab":"search"}"#) == "ok")
        #expect(session.handle("ls").hasPrefix("Search\n"))
        #expect(session.handle(#"do selectTab {"tab":"account"}"#) == "ok")
        #expect(session.handle("ls").hasPrefix("AccountGuest\n"))
    }

    @Test func `the tab bar and the stack show their own state`() {
        let tabs = Harness().tabNavigator()
        tabs.home.push(.legacy(LegacyScreen(.albumById("1"))))

        #expect(tabs.introspectionNode.name == "TabBar")
        #expect(tabs.introspectionNode.state as? TabNavigator.State == tabs.state)
        #expect(tabs.home.introspectionNode.name == "Stack")
        #expect(tabs.home.introspectionNode.state as? [String: Int] == ["depth": 1])
    }

    @Test func `an album pushed with its data opens its artist`() {
        let tabs = Harness().tabNavigator()
        let album = AlbumModel(id: "7", appleMusicAlbumData: AppleMusicAlbumData(
            id: "7", title: "T", artist: "A", coverUrl: nil, releaseDate: nil, genre: nil), firebaseAlbumData: nil)
        tabs.home.push(.legacy(LegacyScreen(.album(album))))
        let session = IntrospectionSession(root: tabs)

        #expect(session.handle("ls").contains(#"{"albumId":"7"}"#))
        #expect(session.handle("do OpenArtist") == "ok")
        #expect(tabs.home.top.kind == .artistOfAlbum(albumId: "7"))
    }

    @Test func `pushed screens show what they hold`() {
        let tabs = Harness().tabNavigator()
        let section = HomeSection(name: "New", albums: [])
        tabs.home.push(.legacy(LegacyScreen(.sectionGrid(section, source: .home))))
        let session = IntrospectionSession(root: tabs)

        #expect(session.handle("ls").hasPrefix("SectionGrid\n"))
        #expect(session.handle("ls").contains(#"{"section":"New"}"#))

        tabs.home.push(.legacy(LegacyScreen(.artist(id: "a1"))))
        #expect(session.handle("ls").contains(#"{"artistId":"a1"}"#))
    }

    @Test func `an unknown tab is refused with the list of tabs`() {
        let session = IntrospectionSession(root: Harness().tabNavigator())

        #expect(session.handle(#"do selectTab {"tab":"library"}"#).contains("tabs: home, search, account"))
    }

    @Test func `without music access home and search explain it and account still works`() async {
        let harness = Harness(consent: true)
        harness.app.musicAccess = false
        let tabs = harness.tabNavigator()
        await eventually { !tabs.state.hasMusicAccess }
        let session = IntrospectionSession(root: tabs)

        #expect(session.handle("ls").hasPrefix("MusicAccessUnavailable\n"))
        #expect(session.handle("do OpenSettings") == "ok")
        #expect(harness.backend.events.contains(AnalyticsEvent.openSystemSettingsTap.name))

        #expect(session.handle(#"do selectTab {"tab":"account"}"#) == "ok")
        #expect(session.handle("ls").hasPrefix("AccountGuest\n"))
    }

    @Test func `a control journey logs the same screen views as the views did`() async {
        let harness = Harness(consent: true)
        let tabs = harness.tabNavigator()
        let session = IntrospectionSession(root: tabs)
        func step(_ command: String, screens count: Int) async {
            _ = session.handle(command)
            await eventually { harness.backend.screens.count == count }
        }

        tabs.cameIntoView()
        await eventually { harness.backend.screens.count == 1 }
        await step(#"do OpenAlbum {"id":"1"}"#, screens: 2)
        await step("do goBack", screens: 3)
        await step(#"do selectTab {"tab":"search"}"#, screens: 4)
        await step(#"do selectTab {"tab":"account"}"#, screens: 5)
        await step(#"do selectTab {"tab":"home"}"#, screens: 6)

        #expect(harness.backend.screens == ["home", "album_details", "home", "search", "account_guest", "home"])
    }

    @Test func `switching back to a tab logs the screen on its top, not its root`() async {
        let harness = Harness(consent: true)
        let tabs = harness.tabNavigator()
        tabs.cameIntoView()
        tabs.home.send(action: .open(.albumById("1")))
        tabs.send(action: .selectTab(.search))
        await eventually { harness.backend.screens.last == "search" }

        tabs.send(action: .selectTab(.home))
        await eventually { harness.backend.screens.last == "album_details" }

        #expect(harness.backend.screens.suffix(2) == ["search", "album_details"])
    }

    private static func kind(_ name: String) -> LegacyScreen.Kind {
        let section = HomeSection(name: "Nowości", analyticsName: "New Releases", albums: [])
        let album = AlbumModel(id: "7", appleMusicAlbumData: AppleMusicAlbumData(
            id: "7", title: "T", artist: "A", coverUrl: nil, releaseDate: nil, genre: nil), firebaseAlbumData: nil)
        return switch name {
        case "home": .home
        case "search": .search
        case "account": .account
        case "accountGuest": .accountGuest
        case "sectionGrid": .sectionGrid(section, source: .account)
        case "album": .album(album)
        case "albumById": .albumById("9")
        case "artist": .artist(id: "a1")
        default: .artistOfAlbum(albumId: "9")
        }
    }

    @Test(arguments: [
        ("home", ["screen_name": "home"]),
        ("search", ["screen_name": "search"]),
        ("account", ["screen_name": "account"]),
        ("accountGuest", ["screen_name": "account_guest"]),
        ("sectionGrid", ["screen_name": "section_grid", "section": "New Releases", "source": "account"]),
        ("album", ["screen_name": "album_details", "album_id": "7"]),
        ("albumById", ["screen_name": "album_details", "album_id": "9"]),
        ("artist", ["screen_name": "artist_details"]),
        ("artistOfAlbum", ["screen_name": "artist_details"]),
    ])
    func `each screen logs its screen view with today's parameters`(kind: String, parameters: [String: String]) async {
        let harness = Harness(consent: true)
        let tabs = harness.tabNavigator()
        tabs.cameIntoView()
        await eventually { harness.backend.screens == ["home"] }

        tabs.home.send(action: .open(Self.kind(kind)))
        await eventually { harness.backend.screenViews.count == 2 }

        let logged = harness.backend.screenViews.last?.filter { $0.key != "screen_class" }
        #expect(logged == parameters)
    }
}
