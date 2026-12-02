import AccountUseCases
import Analytics
import CoreApp
import Foundation
import IntrospectionKit
import LoginUseCases
import Models
import Testing
@testable import Account

struct AccountViewModelTests {
    private let account = StubAccountUseCases()
    private let login = StubLoginUseCases()
    private let analytics: AnalyticsManager
    private let backend: StubAnalyticsBackend
    private let players = MusicPlayerManager(userDefaultsManager: UserDefaultsManager(
        defaults: UserDefaults(suiteName: "Players.\(UUID())")!))
    private let requests = AccountRequests()

    init() {
        (analytics, backend) = makeAnalytics()
    }

    private func viewModel() -> AccountViewModel {
        AccountViewModel(getAccount: account, setAccount: account, getLogin: login, setLogin: login, players: players,
                         analytics: analytics,
                         openAlbum: { [requests] in requests.albums.append($0.id) },
                         openSection: { [requests] in requests.grids.append($0) },
                         present: { [requests] in requests.sheets.append($0) })
    }

    private func loaded(rated: [AlbumModel] = [Fixture.album("r1", rating: 8)], favorites: [AlbumModel] = [],
                        recentlyListened: [AlbumModel] = []) async -> AccountViewModel {
        account.rated = .success(rated)
        account.favorites = .success(favorites)
        account.recentlyListened = .success(recentlyListened)
        let viewModel = viewModel()
        viewModel.focused()
        await viewModel.settled()
        return viewModel
    }

    // MARK: Loading

    @Test func `the first focus loads everything`() async {
        login.profile = .success(FirebaseUserProfile(email: "a@b.c", firstName: "Ann", lastName: "Lee"))
        let viewModel = await loaded(favorites: [Fixture.album("f1")], recentlyListened: [Fixture.album("l1")])

        #expect(viewModel.state.phase == .ready)
        #expect(viewModel.state.profile?.firstName == "Ann")
        #expect(viewModel.state.rated.map(\.id) == ["r1"])
        #expect(viewModel.state.favorites.map(\.id) == ["f1"])
        #expect(viewModel.state.recentlyListened.map(\.id) == ["l1"])
    }

    @Test func `coming back refreshes only the rated albums`() async {
        let viewModel = await loaded()
        account.rated = .success([Fixture.album("r1", rating: 8), Fixture.album("r2", rating: 6)])

        viewModel.focused()
        await viewModel.settled()

        #expect(account.sectionPlayers.count == 1)
        #expect(account.ratedCount == 1)
        #expect(viewModel.state.rated.map(\.id) == ["r1", "r2"])
    }

    @Test func `rated albums that cannot be refreshed stay on screen`() async {
        let viewModel = await loaded()
        account.rated = .failure(StubError())

        viewModel.focused()
        await viewModel.settled()

        #expect(viewModel.state.rated.map(\.id) == ["r1"])
    }

    @Test func `without a signed in user nothing loads and the next focus tries again`() async {
        account.userId = nil
        let viewModel = viewModel()
        viewModel.focused()
        await viewModel.settled()
        #expect(!viewModel.state.hasLoaded)

        account.userId = "u"
        viewModel.focused()
        await viewModel.settled()

        #expect(viewModel.state.hasLoaded)
        #expect(account.sectionPlayers.count == 1)
    }

    @Test func `a profile that cannot be read leaves the account as it was`() async {
        login.profile = .failure(StubError())
        let viewModel = viewModel()
        viewModel.focused()
        await viewModel.settled()

        #expect(!viewModel.state.hasLoaded)
        #expect(viewModel.state.phase == .ready)
    }

    @Test func `a refresh changes nothing until every fetch is back`() async {
        let viewModel = await loaded()
        account.rated = .success([])
        account.sectionsDelay = .milliseconds(200)

        viewModel.send(action: .refresh)
        #expect(viewModel.state.isRefreshing)
        try? await Task.sleep(for: .milliseconds(50))
        #expect(viewModel.state.rated.map(\.id) == ["r1"])
        await viewModel.settled()

        #expect(viewModel.state.rated.isEmpty)
        #expect(!viewModel.state.isRefreshing)
        #expect(backend.logged(.pullToRefresh(screen: .account)))
    }

    @Test func `a section that fails on refresh keeps what is shown`() async {
        let viewModel = await loaded(recentlyListened: [Fixture.album("l1")])
        players.set(.appleMusic, for: "u")
        account.rated = .failure(StubError())
        account.recentlyListened = .failure(StubError())

        viewModel.send(action: .refresh)
        await viewModel.settled()

        #expect(viewModel.state.rated.map(\.id) == ["r1"])
        #expect(viewModel.state.recentlyListened.map(\.id) == ["l1"])
    }

    // MARK: Parity 12, 16, 17

    @Test(arguments: [
        ([8.0, 6, 7, 9], nil as Double?),
        ([8.0, 6, 7, 9, 10], 8.0),
        ([8.0, 6, 7, 9, 10, 0], 8.0),
    ])
    func `the average shows from five ratings, zeros left out`(ratings: [Double], average: Double?) async {
        let rated = ratings.enumerated().map { Fixture.album("r\($0.offset)", rating: $0.element) }
        let viewModel = await loaded(rated: rated)

        #expect(viewModel.state.averageRating == average)
    }

    @Test(arguments: [(3, false), (4, true)])
    func `sharing needs exactly four favorites`(count: Int, canShare: Bool) async {
        let favorites = (0..<count).map { Fixture.album("f\($0)") }
        let viewModel = await loaded(favorites: favorites)

        #expect(viewModel.state.canShareFavorites == canShare)
        viewModel.send(action: .shareFavorites)
        await viewModel.settled()
        #expect(requests.sheets == (canShare ? [.favoritesShare] : []))
    }

    @Test func `a new player reloads the recently listened`() async {
        let viewModel = await loaded()
        players.set(.appleMusic, for: "u")
        account.recentlyListened = .success([Fixture.album("l1")])

        viewModel.playerChanged(.appleMusic)
        await viewModel.settled()

        #expect(account.recentsPlayers == [.appleMusic])
        #expect(viewModel.state.recentlyListened.map(\.id) == ["l1"])
    }

    @Test func `a player change before the first visit fetches nothing`() async {
        let viewModel = viewModel()
        players.set(.appleMusic, for: "u")

        viewModel.playerChanged(.appleMusic)
        await viewModel.settled()

        #expect(account.recentsPlayers.isEmpty)
        #expect(viewModel.state.hasLoaded == false)
    }

    @Test func `recently listened that cannot be read is hidden`() async {
        let viewModel = await loaded(recentlyListened: [Fixture.album("l1")])
        players.set(.appleMusic, for: "u")
        account.recentlyListened = .failure(StubError())

        viewModel.playerChanged(.appleMusic)
        await viewModel.settled()

        #expect(viewModel.state.recentlyListened.isEmpty)
    }

    @Test(arguments: [
        (MusicPlayer?.none, false as Bool?, MusicPlayer?.none),
        (.appleMusic, nil, .appleMusic),
        (.spotify, false, nil),
        (.spotify, true, .spotify),
    ])
    func `spotify recents need premium`(player: MusicPlayer?, premium: Bool?, asked: MusicPlayer?) async {
        if let player { players.set(player, for: "u") }
        login.profile = .success(FirebaseUserProfile(email: "a@b.c", firstName: nil, lastName: nil, hasSpotifyPremium: premium))

        _ = await loaded()

        #expect(account.sectionPlayers == [asked])
    }

    @Test func `a player change with no player clears the recently listened`() async {
        let viewModel = await loaded(recentlyListened: [Fixture.album("l1")])

        viewModel.playerChanged(nil)
        await viewModel.settled()

        #expect(viewModel.state.recentlyListened.isEmpty)
        #expect(account.recentsPlayers.isEmpty)
    }

    // MARK: Taps

    @Test(arguments: [
        (AccountSection.Kind.favorites, "f1", AnalyticsEvent.albumTap(source: .favorites, albumId: "f1")),
        (.ratings, "r1", .albumTap(source: .accountSection, albumId: "r1", section: "Ratings")),
        (.recentlyListened, "l1", .albumTap(source: .accountSection, albumId: "l1", section: "Recently Listened")),
    ])
    func `taps are logged with their source and section`(kind: AccountSection.Kind, id: String, event: AnalyticsEvent) async {
        let viewModel = await loaded(favorites: [Fixture.album("f1")], recentlyListened: [Fixture.album("l1")])

        viewModel.send(action: .openAlbum(id: id, section: kind))
        await viewModel.settled()

        #expect(requests.albums == [id])
        #expect(backend.logged(event))
    }

    @Test func `an album not in its section is ignored`() async {
        let viewModel = await loaded()

        viewModel.send(action: .openAlbum(id: "r1", section: .favorites))
        await viewModel.settled()

        #expect(requests.albums.isEmpty)
    }

    @Test func `see all opens the section's grid`() async {
        let viewModel = await loaded()

        viewModel.send(action: .seeAll(.ratings))
        await viewModel.settled()

        #expect(requests.grids == [AccountSection(kind: .ratings, albums: [Fixture.album("r1", rating: 8)])])
    }

    @Test func `see all on an empty section is ignored`() async {
        let viewModel = await loaded()

        viewModel.send(action: .seeAll(.recentlyListened))
        await viewModel.settled()

        #expect(requests.grids.isEmpty)
    }

    @Test func `managing favorites is logged with its source and opens the manager`() async {
        let viewModel = await loaded()

        viewModel.send(action: .manageFavorites(source: "empty_slot"))
        await viewModel.settled()

        #expect(requests.sheets == [.favoritesManager])
        #expect(backend.logged(.favoritesManageTap(source: "empty_slot")))
    }

    @Test(arguments: [(AccountViewModel.Action.editProfile, AppSheet.editProfile), (.openSettings, .settings)])
    func `the profile and settings buttons open their sheets`(action: AccountViewModel.Action, sheet: AppSheet) async {
        let viewModel = await loaded()

        viewModel.send(action: action)
        await viewModel.settled()

        #expect(requests.sheets == [sheet])
    }

    @Test func `sharing the card's image is logged`() {
        viewModel().shareImageTapped()

        #expect(backend.logged(.favoritesShareImageTap))
    }

    // MARK: Saving (parity 13)

    @Test func `favorites are saved at once, at most four`() async {
        let viewModel = await loaded()
        let five = (0..<5).map { Fixture.album("f\($0)") }

        viewModel.saveFavorites(five)
        #expect(viewModel.state.favorites.count == 4)
        await viewModel.settled()

        #expect(account.savedFavoriteIds == [["f0", "f1", "f2", "f3"]])
    }

    @Test func `a failed favorites save resyncs from the server`() async {
        let viewModel = await loaded(favorites: [Fixture.album("f1")])
        account.failsToSaveFavorites = true
        account.favorites = .success([Fixture.album("server")])

        viewModel.saveFavorites([Fixture.album("f1"), Fixture.album("f2")])
        await viewModel.settled()

        #expect(viewModel.state.favorites.map(\.id) == ["server"])
    }

    @Test func `a failed favorites save with no server answer keeps the choice`() async {
        let viewModel = await loaded()
        account.failsToSaveFavorites = true
        account.favorites = .failure(StubError())

        viewModel.saveFavorites([Fixture.album("f2")])
        await viewModel.settled()

        #expect(viewModel.state.favorites.map(\.id) == ["f2"])
    }

    @Test func `a saved profile sends only the names and keeps the player flags`() async {
        login.profile = .success(FirebaseUserProfile(email: "a@b.c", firstName: "Ann", lastName: nil, hasSpotifyPremium: true,
                                                      mainMusicPlayer: "spotify"))
        let viewModel = await loaded()

        viewModel.saveProfile(firstName: "Bo", lastName: "")
        await viewModel.settled()

        let sent = login.savedProfiles.first
        #expect(sent?.firstName == "Bo")
        #expect(sent?.lastName == nil)
        #expect(sent?.hasSpotifyPremium == nil)
        #expect(viewModel.state.profile?.firstName == "Bo")
        #expect(viewModel.state.profile?.hasSpotifyPremium == true)
        #expect(backend.logged(.editProfileSave))
    }

    @Test func `a profile that cannot be saved stays as it was`() async {
        login.profile = .success(FirebaseUserProfile(email: "a@b.c", firstName: "Ann", lastName: nil))
        let viewModel = await loaded()
        login.failsToSave = true

        viewModel.saveProfile(firstName: "Bo", lastName: "Li")
        await viewModel.settled()

        #expect(viewModel.state.profile?.firstName == "Ann")
    }

    @Test func `a profile is saved only for a signed in user`() async {
        let viewModel = await loaded()
        account.userId = nil

        viewModel.saveProfile(firstName: "Bo", lastName: "Li")
        await viewModel.settled()

        #expect(login.savedProfiles.isEmpty)
    }

    @Test(arguments: [("", "", false, false), ("Bo", "", false, true), ("", "Li", false, true), ("Bo", "Li", true, false)])
    func `a profile with both names empty cannot be saved`(first: String, last: String, isSaving: Bool, canSave: Bool) {
        #expect(AccountViewModel.canSaveProfile(firstName: first, lastName: last, isSaving: isSaving) == canSave)
    }

    // MARK: Names

    @Test(arguments: [
        (FirebaseUserProfile(email: "a@b.c", firstName: "Ann", lastName: "Lee"), "Ann Lee", "AL"),
        (FirebaseUserProfile(email: "ann@b.c", firstName: nil, lastName: nil), "ann@b.c", "A"),
        (FirebaseUserProfile(email: nil, firstName: nil, lastName: nil), "", "?"),
    ])
    func `the name and initials come from the profile`(profile: FirebaseUserProfile, name: String, initials: String) {
        #expect(AccountViewModel.displayName(of: profile) == name)
        #expect(AccountViewModel.initials(of: profile) == initials)
    }

    // MARK: Node

    @Test func `the node lists every action and they reach the view model`() async {
        let viewModel = await loaded(favorites: (0..<4).map { Fixture.album("f\($0)") })
        let session = IntrospectionSession(root: viewModel)

        #expect(session.handle("ls").hasPrefix("Account\n"))
        #expect(session.handle("ls").hasSuffix(
            "actions Refresh, OpenAlbum {id, section}, SeeAll {section}, ManageFavorites, EditProfile, ShareFavorites, OpenSettings"))
        #expect(session.handle(#"do OpenAlbum {"id":"r1","section":"ratings"}"#) == "ok")
        #expect(session.handle(#"do SeeAll {"section":"ratings"}"#) == "ok")
        #expect(session.handle("do ManageFavorites") == "ok")
        #expect(session.handle("do EditProfile") == "ok")
        #expect(session.handle("do ShareFavorites") == "ok")
        #expect(session.handle("do OpenSettings") == "ok")
        #expect(session.handle("do Refresh") == "ok")
        await viewModel.settled()

        #expect(requests.albums == ["r1"])
        #expect(requests.grids.count == 1)
        #expect(requests.sheets == [.favoritesManager, .editProfile, .favoritesShare, .settings])
    }
}
