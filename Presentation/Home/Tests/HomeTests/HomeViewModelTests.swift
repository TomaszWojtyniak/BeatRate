import Analytics
import CoreApp
import Foundation
import IntrospectionKit
import Models
import Testing
@testable import Home

struct HomeViewModelTests {
    private let useCases = StubHomeUseCases()
    private let shelves = StubHomeShelvesUseCase()
    private let players = MusicPlayerManager(userDefaultsManager: UserDefaultsManager(defaults: UserDefaults(suiteName: FileManager.default.temporaryDirectory.appending(path: "HomeTests.\(UUID())").path)!))
    private let analytics: AnalyticsManager
    private let backend: StubAnalyticsBackend
    private var openedAlbums: [AlbumModel] { opened.albums }
    private var openedSections: [HomeSection] { opened.sections }
    private let opened = Opened()

    private static let album = AlbumModel(
        id: "a",
        appleMusicAlbumData: AppleMusicAlbumData(id: "a", title: "Album", artist: "Artist", coverUrl: nil, releaseDate: nil, genre: nil),
        firebaseAlbumData: nil
    )
    private static let section = HomeSection(name: "New", analyticsName: "new", albums: [album])

    init() {
        (analytics, backend) = makeAnalytics()
    }

    private func viewModel() -> HomeViewModel {
        HomeViewModel(getHome: useCases, setHome: useCases, getShelves: shelves, players: players, analytics: analytics,
                      crashLogger: CrashLogger(backend: NoCrashBackend()),
                      openAlbum: { [opened] in opened.albums.append($0) },
                      openSection: { [opened] in opened.sections.append($0) })
    }

    private func loaded(_ sections: [HomeSection] = [section]) async -> HomeViewModel {
        useCases.results = [.success(sections)]
        let viewModel = viewModel()
        viewModel.focused()
        await viewModel.settled()
        return viewModel
    }

    @Test func `home loads on its first focus, not before`() async {
        useCases.results = [.success([Self.section])]
        let viewModel = viewModel()
        await viewModel.settled()
        #expect(viewModel.state.phase == .idle)
        #expect(useCases.fetchCount == 0)

        viewModel.focused()
        await viewModel.settled()

        #expect(viewModel.state.phase == .ready)
        #expect(useCases.fetchCount == 1)
    }

    // The old view's `.task` reloaded on every appear: ratings made on an album, or a
    // sign-in or sign-out, show on the feed's chips when it comes back.
    @Test func `a feed focused again reloads quietly`() async {
        let viewModel = await loaded()
        let rated = HomeSection(name: "New", analyticsName: "new", albums: [Self.album, Self.album])
        useCases.results = [.success([rated])]

        viewModel.focused()
        #expect(viewModel.state.phase == .ready)
        await viewModel.settled()

        #expect(useCases.fetchCount == 2)
        #expect(viewModel.state.sections == [rated])
    }

    @Test(arguments: [(1, HomeViewModel.State.Phase.ready), (0, .empty)])
    func `loaded sections show the feed and an empty answer shows the empty state`(count: Int, phase: HomeViewModel.State.Phase) async {
        let viewModel = await loaded(Array(repeating: Self.section, count: count))

        #expect(viewModel.state.phase == phase)
        #expect(viewModel.state.sections.count == count)
    }

    @Test func `a failed refresh keeps the feed on screen`() async {
        let viewModel = await loaded()
        useCases.results = [.failure(StubError())]

        viewModel.send(action: .refresh)
        #expect(viewModel.state.isRefreshing)
        await viewModel.settled()

        #expect(viewModel.state.phase == .ready)
        #expect(viewModel.state.sections == [Self.section])
        #expect(!viewModel.state.isRefreshing)
    }

    @Test func `the unrated shelf loads for the user's player and opens its albums`() async {
        let unrated = AlbumModel(id: "u", appleMusicAlbumData: .albumPlaceholder, firebaseAlbumData: nil)
        shelves.unrated = [unrated]
        players.set(.spotify, for: "u1")

        let viewModel = await loaded()
        #expect(viewModel.state.unrated == [unrated])
        #expect(shelves.players == [.spotify])

        viewModel.send(action: .openAlbum(id: "u"))
        await viewModel.settled()
        #expect(openedAlbums.map(\.id) == ["u"])
    }

    @Test func `only pull to refresh asks for the listening history anew`() async {
        let viewModel = await loaded()
        viewModel.focused()
        await viewModel.settled()
        viewModel.send(action: .refresh)
        await viewModel.settled()

        #expect(shelves.refreshes == [false, false, true])
    }

    @Test func `an unrated shelf that fails to load keeps what is on screen`() async {
        shelves.unrated = [Self.album]
        let viewModel = await loaded()
        shelves.unrated = nil

        viewModel.focused()
        await viewModel.settled()

        #expect(viewModel.state.unrated == [Self.album])
    }

    @Test func `a failed first load shows the failure`() async {
        useCases.results = [.failure(StubError())]
        let viewModel = viewModel()
        viewModel.focused()
        await viewModel.settled()

        #expect(viewModel.state.phase == .failed)
    }

    @Test func `refresh clears the cache, reloads and logs the pull`() async {
        let viewModel = await loaded()

        viewModel.send(action: .refresh)
        await viewModel.settled()

        #expect(useCases.clearCount == 1)
        #expect(useCases.fetchCount == 2)
        #expect(backend.logged(.pullToRefresh(screen: .home)))
    }

    @Test func `a cache that cannot be cleared still reloads`() async {
        let viewModel = await loaded()
        useCases.failsToClear = true

        viewModel.send(action: .refresh)
        await viewModel.settled()

        #expect(useCases.fetchCount == 2)
        #expect(!viewModel.state.isRefreshing)
    }

    @Test func `retry logs its tap and loads again`() async {
        useCases.results = [.failure(StubError()), .success([Self.section])]
        let viewModel = viewModel()
        viewModel.focused()
        await viewModel.settled()

        viewModel.send(action: .retry)
        #expect(viewModel.state.phase == .loading)
        await viewModel.settled()

        #expect(viewModel.state.phase == .ready)
        #expect(backend.logged(.retryTap(screen: .home)))
    }

    @Test func `opening an album logs the tap with its section and opens it`() async {
        let viewModel = await loaded()

        viewModel.send(action: .openAlbum(id: "a"))
        await viewModel.settled()

        #expect(openedAlbums.map(\.id) == ["a"])
        #expect(backend.logged(.albumTap(source: .homeSection, albumId: "a", section: "new")))
    }

    @Test(arguments: [HomeViewModel.Action.openAlbum(id: "nope"), .seeAll(section: "nope")])
    func `an album or section not in the feed is ignored`(action: HomeViewModel.Action) async {
        let viewModel = await loaded()

        viewModel.send(action: action)
        await viewModel.settled()

        #expect(openedAlbums.isEmpty)
        #expect(openedSections.isEmpty)
        #expect(!backend.events.contains { $0.name == "album_tap" })
    }

    @Test func `see all opens the section's grid`() async {
        let viewModel = await loaded()

        viewModel.send(action: .seeAll(section: "New"))
        await viewModel.settled()

        #expect(openedSections == [Self.section])
    }

    @Test func `the node lists every action and the state`() async {
        let viewModel = await loaded()

        let listing = IntrospectionSession(root: viewModel).handle("ls")

        #expect(listing.hasPrefix("Home\n"))
        #expect(listing.contains(#""phase":"ready""#))
        #expect(listing.hasSuffix("actions OpenAlbum {id}, SeeAll {section}, Refresh, Retry"))
    }

    @Test func `the node's actions reach the view model`() async {
        let viewModel = await loaded()
        let session = IntrospectionSession(root: viewModel)

        #expect(session.handle(#"do OpenAlbum {"id":"a"}"#) == "ok")
        #expect(session.handle(#"do SeeAll {"section":"New"}"#) == "ok")
        #expect(session.handle("do Refresh") == "ok")
        await viewModel.settled()
        #expect(session.handle("do Retry") == "ok")
        await viewModel.settled()

        #expect(openedAlbums.count == 1)
        #expect(openedSections.count == 1)
        #expect(useCases.fetchCount == 3)
    }
}

/// What the feed asked to open, in order.
final class Opened {
    var albums: [AlbumModel] = []
    var sections: [HomeSection] = []
}
