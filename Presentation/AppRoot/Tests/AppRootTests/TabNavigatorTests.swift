import Account
import Analytics
import CoreApp
import IntrospectionKit
import Models
import Settings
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
        tabs.home.push(Harness().screens.route(.artist(id: "1")) { _ in })

        tabs.send(action: .selectTab(.home))

        #expect(tabs.home.state.path.isEmpty)
    }

    @Test func `logging in on the account tab shows the account at once`() async {
        let harness = Harness()
        let tabs = harness.tabNavigator()
        tabs.send(action: .selectTab(.account))

        harness.session.update(isLoggedIn: true)
        await eventually { tabs.account.state.root.screenName == "account" }

        #expect(tabs.state.selected == .account)
        #expect(IntrospectionSession(root: tabs).handle("ls").hasPrefix("Account\n"))
    }

    @Test func `logging in swaps the account root and clears its path`() async {
        let harness = Harness()
        let tabs = harness.tabNavigator()
        #expect(tabs.account.state.root.screenName == "account_guest")
        tabs.account.push(Harness().screens.route(.artist(id: "1")) { _ in })

        harness.session.update(isLoggedIn: true)
        await eventually { tabs.account.state.root.screenName == "account" }

        #expect(tabs.account.state.root.screenName == "account")
        #expect(tabs.account.state.path.isEmpty)
    }

    @Test func `a guest focusing the account tab is prompted once per session`() async {
        let harness = Harness(consent: true)
        let tabs = harness.tabNavigator()
        tabs.cameIntoView()

        tabs.send(action: .selectTab(.account))
        await eventually { !harness.loginRequests.isEmpty }
        #expect(harness.loginRequests == [.account])

        tabs.send(action: .selectTab(.home))
        tabs.send(action: .selectTab(.account))
        await eventually { harness.backend.screens.filter { $0 == "account_guest" }.count == 2 }

        #expect(harness.backend.screens.filter { $0 == "account_guest" }.count == 2)
        #expect(harness.loginRequests == [.account])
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
        let harness = Harness()
        let tabs = harness.tabNavigator()
        let session = IntrospectionSession(root: tabs)
        tabs.cameIntoView()
        await eventually { session.handle("ls").contains(#""phase":"ready""#) }

        #expect(session.handle("ls").hasPrefix("Home\n"))
        #expect(session.handle("ls").hasSuffix("goBack, selectTab {tab}"))

        #expect(session.handle(#"do OpenAlbum {"id":"1"}"#) == "ok")
        await eventually { session.handle("ls").hasPrefix("AlbumDetails\n") }
        #expect(session.handle("ls").hasPrefix("AlbumDetails\n"))
        #expect(session.handle("ls").contains(#""albumId":"1""#))

        await eventually { session.handle("ls").contains(#""hasLoadedRating":true"#) }
        #expect(session.handle("do OpenArtist") == "ok")
        await eventually { session.handle("ls").hasPrefix("ArtistDetails\n") }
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
        tabs.home.push(Harness().screens.route(.artist(id: "1")) { _ in })

        #expect(tabs.introspectionNode.name == "TabBar")
        #expect(tabs.introspectionNode.state as? TabNavigator.State == tabs.state)
        #expect(tabs.home.introspectionNode.name == "Stack")
        #expect(tabs.home.introspectionNode.state as? [String: Int] == ["depth": 1])
    }

    @Test func `an album pushed with its data opens its artist`() async {
        let tabs = Harness().tabNavigator()
        let album = AlbumModel(id: "7", appleMusicAlbumData: AppleMusicAlbumData(
            id: "7", title: "T", artist: "A", coverUrl: nil, releaseDate: nil, genre: nil), firebaseAlbumData: nil)
        tabs.home.send(action: .open(.album(album)))
        let session = IntrospectionSession(root: tabs)

        #expect(session.handle("ls").contains(#""albumId":"7""#))
        #expect(session.handle("do OpenArtist") == "ok")
        await eventually { if case .artist = tabs.home.top { true } else { false } }
        guard case .artist(let artist) = tabs.home.top else { Issue.record("no artist on top"); return }
        #expect(artist.state.source == .albumId("7"))
    }

    @Test func `signing out reaches the albums on every stack`() async {
        let harness = Harness()
        harness.session.update(isLoggedIn: true)
        let tabs = harness.tabNavigator()
        tabs.home.send(action: .open(.album(StubHomeUseCases.album)))
        tabs.search.send(action: .open(.albumById("9")))
        guard case .album(let album) = tabs.home.top, case .album(let other) = tabs.search.top else {
            Issue.record("no albums on top"); return
        }
        await eventually { album.state.hasLoadedRating && other.state.hasLoadedRating }
        tabs.send(action: .selectTab(.account))
        #expect(album.state.playUrl != nil)

        harness.session.update(isLoggedIn: false)
        await eventually { !album.state.isLoggedIn && !other.state.isLoggedIn }

        #expect(album.state.playUrl == nil)
        #expect(other.state.playUrl == nil)
    }

    @Test func `a player restored after sign-in reaches the open albums`() async {
        let harness = Harness()
        harness.session.update(isLoggedIn: true)
        let tabs = harness.tabNavigator()
        tabs.search.send(action: .open(.albumById("9")))
        guard case .album(let album) = tabs.search.top else { Issue.record("no album on top"); return }
        await eventually { album.state.phase == .ready }

        harness.players.set(.spotify, for: "u1")
        await eventually { album.state.player == .spotify }

        #expect(album.state.player == .spotify)
        #expect(album.state.playUrl?.host()?.contains("spotify") == true)
    }

    @Test func `pushed screens show what they hold`() {
        let tabs = Harness().tabNavigator()
        let section = HomeSection(name: "New", albums: [])
        tabs.home.send(action: .open(.sectionGrid(section, source: .home)))
        let session = IntrospectionSession(root: tabs)

        #expect(session.handle("ls").hasPrefix("SectionGrid\n"))
        #expect(session.handle("ls").contains(#""title":{"named":{"name":"New"}}"#))

        tabs.home.send(action: .open(.artist(id: "a1")))
        #expect(session.handle("ls").contains(#""source":{"artistId":"a1"}"#))
    }

    @Test func `an album on an artist opens it`() async {
        let tabs = Harness().tabNavigator()
        tabs.home.send(action: .open(.artist(id: "a1")))
        let session = IntrospectionSession(root: tabs)
        await eventually { session.handle("ls").contains(#""phase":"ready""#) }

        #expect(session.handle(#"do OpenAlbum {"id":"1"}"#) == "ok")
        await eventually { session.handle("ls").hasPrefix("AlbumDetails\n") }

        #expect(session.handle("ls").contains(#""albumId":"1""#))
    }

    @Test func `see all on an artist opens a grid named by its kind`() async {
        let tabs = Harness().tabNavigator()
        tabs.home.send(action: .open(.artist(id: "a1")))
        let session = IntrospectionSession(root: tabs)
        await eventually { session.handle("ls").contains(#""phase":"ready""#) }

        #expect(session.handle(#"do SeeAll {"section":"albums"}"#) == "ok")
        await eventually { session.handle("ls").hasPrefix("SectionGrid\n") }

        let listing = session.handle("ls")
        #expect(listing.contains(#""title":{"artist":{"kind":"albums"}}"#))
        #expect(listing.contains(#""source":"artist_details""#))
        #expect(listing.contains(#""analyticsName":"Albums""#))
    }

    @Test func `home loads once the tabs come into view`() async {
        let harness = Harness(consent: true)
        let tabs = harness.tabNavigator()
        await tabs.settled()
        #expect(harness.home.fetchCount == 0)

        tabs.cameIntoView()
        await eventually { harness.home.fetchCount == 1 }

        guard case .home(let home) = tabs.home.state.root else { Issue.record("home is not a view model"); return }
        await eventually { home.state.phase == .ready }
        #expect(home.state.phase == .ready)
        #expect(harness.home.fetchCount == 1)
    }

    @Test func `going back to home loads the feed again`() async {
        let harness = Harness(consent: true)
        let tabs = harness.tabNavigator()
        tabs.cameIntoView()
        let session = IntrospectionSession(root: tabs)
        await eventually { session.handle("ls").contains(#""phase":"ready""#) }

        _ = session.handle(#"do OpenAlbum {"id":"1"}"#)
        await eventually { tabs.home.state.path.count == 1 }
        tabs.home.send(action: .goBack)
        await eventually { harness.home.fetchCount == 2 }

        #expect(harness.home.fetchCount == 2)
    }

    @Test func `home behind the no-access screen does not load until access returns`() async {
        let harness = Harness(consent: true)
        harness.app.musicAccess = false
        let tabs = harness.tabNavigator()
        await eventually { !tabs.state.hasMusicAccess }
        tabs.cameIntoView()
        await tabs.settled()
        #expect(harness.home.fetchCount == 0)

        harness.app.musicAccess = true
        tabs.send(action: .sceneBecameActive)
        await eventually { harness.home.fetchCount == 1 }

        #expect(harness.home.fetchCount == 1)
    }

    @Test func `ls shows Home with its own actions`() async {
        let harness = Harness(consent: true)
        let tabs = harness.tabNavigator()
        tabs.cameIntoView()
        await eventually { harness.home.fetchCount == 1 }
        let session = IntrospectionSession(root: tabs)
        await eventually { session.handle("ls").contains(#""phase":"ready""#) }

        let listing = session.handle("ls")
        #expect(listing.hasPrefix("Home\n"))
        #expect(listing.hasSuffix("actions OpenAlbum {id}, SeeAll {section}, Refresh, Retry, goBack, selectTab {tab}"))
    }

    @Test(arguments: [(true, "account"), (false, "account_guest")])
    func `the account tab's first screen follows the session`(isLoggedIn: Bool, screen: String) {
        let harness = Harness()
        harness.session.update(isLoggedIn: isLoggedIn)

        #expect(harness.tabNavigator().account.state.root.screenName == screen)
    }

    @Test func `see all on home opens the section's grid`() async {
        let harness = Harness()
        let tabs = harness.tabNavigator()
        tabs.cameIntoView()
        let session = IntrospectionSession(root: tabs)
        await eventually { session.handle("ls").contains(#""phase":"ready""#) }

        #expect(session.handle(#"do SeeAll {"section":"New Releases"}"#) == "ok")
        await eventually { tabs.home.state.path.count == 1 }

        guard case .sectionGrid(let grid) = tabs.home.top else { Issue.record("no grid on top"); return }
        #expect(grid.state.analyticsName == "New Releases")
        #expect(grid.state.source == .home)
    }

    @Test func `search opens an album by id and the album its artist`() async {
        let tabs = Harness().tabNavigator()
        let session = IntrospectionSession(root: tabs)
        tabs.send(action: .selectTab(.search))
        #expect(session.handle(#"do Query {"text":"nine"}"#) == "ok")
        await eventually { session.handle("ls").contains(#""isSearching":false"#) && session.handle("ls").contains(#""id":"9""#) }

        #expect(session.handle(#"do OpenAlbum {"id":"9"}"#) == "ok")
        await eventually { if case .album = tabs.search.top { true } else { false } }
        guard case .album(let album) = tabs.search.top else { Issue.record("no album on top"); return }
        #expect(album.state.albumId == "9")
        await eventually { album.state.phase == .ready }
        #expect(session.handle("do OpenArtist") == "ok")
        await eventually { if case .artist = tabs.search.top { true } else { false } }
        guard case .artist(let artist) = tabs.search.top else { Issue.record("no artist on top"); return }
        #expect(artist.state.source == .albumId("9"))
    }

    @Test func `search opens an artist it found`() async {
        let tabs = Harness().tabNavigator()
        let session = IntrospectionSession(root: tabs)
        tabs.send(action: .selectTab(.search))
        #expect(session.handle(#"do Query {"text":"drake"}"#) == "ok")
        await eventually { session.handle("ls").contains(#""isSearching":false"#) && session.handle("ls").contains(#""name":"Artist""#) }

        #expect(session.handle(#"do OpenArtist {"id":"ar"}"#) == "ok")
        await eventually { if case .artist = tabs.search.top { true } else { false } }

        guard case .artist(let artist) = tabs.search.top else { Issue.record("no artist on top"); return }
        #expect(artist.state.source == .artistId("ar"))
    }

    @Test func `search loads its recents on its first focus`() async {
        let harness = Harness(consent: true)
        harness.search.recents = [StubAlbumUseCases.album("r1").appleMusicAlbumData]
        let tabs = harness.tabNavigator()
        tabs.cameIntoView()

        tabs.send(action: .selectTab(.search))
        guard case .search(let search) = tabs.search.state.root else { Issue.record("search is not a view model"); return }
        await eventually { search.state.recents.count == 1 }

        #expect(search.state.recents.map(\.id) == ["r1"])
    }

    @Test func `confirming clear recents reaches search`() async {
        let harness = Harness(consent: true)
        harness.search.recents = [StubAlbumUseCases.album("r1").appleMusicAlbumData]
        let tabs = harness.tabNavigator()
        tabs.cameIntoView()
        tabs.send(action: .selectTab(.search))
        let session = IntrospectionSession(root: tabs)
        guard case .search(let search) = tabs.search.state.root else { Issue.record("search is not a view model"); return }
        await eventually { search.state.recents.count == 1 }

        #expect(session.handle("do ClearRecents") == "ok")
        await eventually { tabs.state.alert == .clearRecents }
        #expect(session.handle("ls").hasPrefix("ClearRecents\n"))
        #expect(session.handle("do Confirm") == "ok")
        // The screen empties at once; the stored recents follow from the effect.
        await eventually { search.state.recents.isEmpty && harness.search.recents.isEmpty }

        #expect(harness.search.recents.isEmpty)
    }

    @Test func `cancelling clear recents keeps them`() async {
        let harness = Harness(consent: true)
        harness.search.recents = [StubAlbumUseCases.album("r1").appleMusicAlbumData]
        let tabs = harness.tabNavigator()
        tabs.cameIntoView()
        tabs.send(action: .selectTab(.search))
        guard case .search(let search) = tabs.search.state.root else { Issue.record("search is not a view model"); return }
        await eventually { search.state.recents.count == 1 }

        search.send(action: .askToClearRecents)
        await eventually { tabs.state.alert == .clearRecents }
        tabs.send(action: .cancelAlert)
        await tabs.settled()

        #expect(tabs.state.alert == nil)
        #expect(search.state.recents.count == 1)
    }

    @Test func `the account loads on its first focus and refreshes its ratings when it comes back`() async {
        let harness = Harness(consent: true)
        harness.session.update(isLoggedIn: true)
        harness.account.rated = [StubAlbumUseCases.album("1")]
        let tabs = harness.tabNavigator()
        tabs.cameIntoView()
        tabs.send(action: .selectTab(.account))
        guard case .account(let account) = tabs.account.state.root else { Issue.record("no account"); return }
        await eventually { account.state.hasLoaded }

        tabs.send(action: .selectTab(.home))
        tabs.send(action: .selectTab(.account))
        await eventually { harness.account.ratedLoads == 1 }

        #expect(harness.account.sectionLoads == 1)
        #expect(harness.account.ratedLoads == 1)
    }

    @Test func `the account's sheets and grid open from its view model`() async {
        let harness = Harness(consent: true)
        harness.session.update(isLoggedIn: true)
        harness.account.rated = [StubAlbumUseCases.album("1")]
        let tabs = harness.tabNavigator()
        tabs.cameIntoView()
        tabs.send(action: .selectTab(.account))
        let session = IntrospectionSession(root: tabs)
        await eventually { session.handle("ls").contains(#""hasLoaded":true"#) }

        #expect(session.handle("do EditProfile") == "ok")
        await eventually { tabs.state.sheets == [.editProfile] }
        tabs.send(action: .dismissTopSheet)
        #expect(session.handle(#"do SeeAll {"section":"ratings"}"#) == "ok")
        await eventually { session.handle("ls").hasPrefix("SectionGrid\n") }

        #expect(session.handle("ls").contains(#""title":{"account":{"kind":"ratings"}}"#))
        #expect(session.handle("ls").contains(#""analyticsName":"Ratings""#))
    }

    @Test func `the account's sheets are view models that hand back to the account`() async {
        let harness = Harness(consent: true)
        harness.session.update(isLoggedIn: true)
        harness.account.favorites = ["1", "2", "3", "4"].map { StubAlbumUseCases.album($0) }
        let tabs = harness.tabNavigator()
        tabs.cameIntoView()
        tabs.send(action: .selectTab(.account))
        let session = IntrospectionSession(root: tabs)
        await eventually { session.handle("ls").contains(#""hasLoaded":true"#) }

        #expect(session.handle("do EditProfile") == "ok")
        await eventually { session.handle("ls").hasPrefix("EditProfile\n") }
        #expect(session.handle("do EditFavorites") == "ok")
        await eventually { session.handle("ls").hasPrefix("FavoritesManager\n") }
        #expect(tabs.state.sheets == [.editProfile, .favoritesManager])
        #expect(session.handle(#"do Remove {"index":0}"#) == "ok")
        #expect(session.handle("do Save") == "ok")
        await eventually { tabs.state.sheets == [.editProfile] }
        await eventually { harness.account.savedFavoriteIds == [["2", "3", "4"]] }
        #expect(session.handle("ls").hasPrefix("EditProfile\n"))
        #expect(session.handle("do Cancel") == "ok")
        await eventually { tabs.state.sheets.isEmpty }

        harness.account.favorites = ["1", "2", "3", "4"].map { StubAlbumUseCases.album($0) }
        #expect(session.handle("do Refresh") == "ok")
        guard case .account(let account) = tabs.account.state.root else { Issue.record("no account"); return }
        await eventually { account.state.canShareFavorites }
        #expect(session.handle("do ShareFavorites") == "ok")
        await eventually { session.handle("ls").hasPrefix("FavoritesShare\n") }
        #expect(session.handle("do Close") == "ok")
        await eventually { tabs.state.sheets.isEmpty }

        #expect(tabs.state.sheets.isEmpty)
    }

    @Test func `a save finishing after its sheet closed lands and leaves a reopened sheet open`() async {
        let harness = Harness(consent: true)
        harness.session.update(isLoggedIn: true)
        let tabs = harness.tabNavigator()
        guard case .account(let account) = tabs.account.state.root else { Issue.record("no account"); return }
        account.focused()
        await eventually { account.state.hasLoaded }

        tabs.send(action: .present(.editProfile))
        let closed = tabs.sheetModel(.editProfile) as? EditProfileViewModel
        closed?.send(action: .save(firstName: "Bo", lastName: "Li"))
        tabs.send(action: .dismiss(.editProfile))
        tabs.send(action: .present(.editProfile))
        tabs.send(action: .present(.favoritesManager))
        let manager = tabs.sheetModel(.favoritesManager) as? FavoritesManagerViewModel
        manager?.send(action: .save)
        tabs.send(action: .dismiss(.favoritesManager))
        tabs.send(action: .present(.favoritesManager))
        await eventually { account.state.profile?.firstName == "Bo" && closed?.state.isSaving == false }
        await eventually { harness.account.savedFavoriteIds == [[]] }

        #expect(tabs.state.sheets == [.editProfile, .favoritesManager])
        #expect(tabs.sheetModel(.editProfile) !== closed)
    }

    @Test func `a deletion finishing after settings closed does not close a reopened one`() async {
        let harness = Harness(consent: true)
        harness.session.update(isLoggedIn: true)
        harness.splash.deletionSignsOut = false
        let tabs = harness.tabNavigator()

        tabs.send(action: .present(.settings))
        tabs.send(action: .present(.deleteAccount))
        let deletion = tabs.sheetModel(.deleteAccount) as? DeleteAccountViewModel
        tabs.send(action: .dismiss(.settings))
        tabs.send(action: .present(.settings))
        deletion?.send(action: .reauthenticated(.cliTest))
        await eventually { harness.splash.deletions == 1 }
        await tabs.settled()

        #expect(tabs.state.sheets == [.settings])
    }

    @Test func `an account made at sign-in opens its album and its sheets`() async {
        let harness = Harness(consent: true)
        harness.account.rated = [StubAlbumUseCases.album("1")]
        let tabs = harness.tabNavigator()
        tabs.cameIntoView()
        tabs.send(action: .selectTab(.account))
        harness.session.update(isLoggedIn: true)
        let session = IntrospectionSession(root: tabs)
        await eventually { session.handle("ls").contains(#""hasLoaded":true"#) }

        #expect(session.handle(#"do OpenAlbum {"id":"1","section":"ratings"}"#) == "ok")
        await eventually { if case .album = tabs.account.top { true } else { false } }
        tabs.account.send(action: .goBack)
        #expect(session.handle("do OpenSettings") == "ok")
        await eventually { tabs.state.sheets == [.settings] }

        #expect(tabs.state.sheets == [.settings])
    }

    @Test func `a new player reaches the visited account`() async {
        let harness = Harness(consent: true)
        harness.session.update(isLoggedIn: true)
        let tabs = harness.tabNavigator()
        guard case .account(let account) = tabs.account.state.root else { Issue.record("no account"); return }
        account.focused()
        await eventually { account.state.hasLoaded }

        harness.players.set(.appleMusic, for: "u1")
        await eventually { harness.account.recentsLoads == 1 }

        #expect(harness.account.recentsLoads == 1)
    }

    @Test func `the guest's settings button opens settings`() async {
        let tabs = Harness().tabNavigator()
        guard case .accountGuest(let guest) = tabs.account.state.root else { Issue.record("no guest"); return }

        guest.send(action: .openSettings)
        await eventually { tabs.state.sheets == [.settings] }

        #expect(tabs.state.sheets == [.settings])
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
        await eventually { harness.backend.screens.count == 1 && session.handle("ls").contains(#""phase":"ready""#) }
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

    private static func destination(_ name: String) -> Destination {
        let section = HomeSection(name: "Nowości", analyticsName: "New Releases", albums: [])
        let album = AlbumModel(id: "7", appleMusicAlbumData: AppleMusicAlbumData(
            id: "7", title: "T", artist: "A", coverUrl: nil, releaseDate: nil, genre: nil), firebaseAlbumData: nil)
        return switch name {
        case "sectionGrid": .sectionGrid(section, source: .account)
        case "album": .album(album)
        case "albumById": .albumById("9")
        case "artist": .artist(id: "a1")
        default: .artistOfAlbum(albumId: "9")
        }
    }

    @Test(arguments: [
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

        await eventually { harness.home.fetchCount == 1 }
        tabs.home.send(action: .open(Self.destination(kind)))
        await eventually { harness.backend.screenViews.count == 2 }

        let logged = harness.backend.screenViews.last?.filter { $0.key != "screen_class" }
        #expect(logged == parameters)
    }
}
