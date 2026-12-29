import Analytics
import CoreApp
import Foundation
import IntrospectionKit
import Login
import Models
import SettingUseCases
import Testing
@testable import Onboarding

struct OnboardingViewModelTests {
    private let settings = StubSettingsUseCases()
    private let albums = StubOnboardingUseCase()
    private let search = StubSearchUseCase()
    private let login = StubLoginUseCases()
    private let analytics: AnalyticsManager
    private let backend: StubAnalyticsBackend
    private let logins = Chosen()
    private let finishes = Chosen()

    init() {
        (analytics, backend) = makeAnalytics()
    }

    private static func album(_ id: String, average: Double? = nil) -> AlbumModel {
        AlbumModel(id: id, appleMusicAlbumData: AppleMusicAlbumData(id: id, title: id, artist: "A", coverUrl: nil, releaseDate: nil, genre: nil),
                   firebaseAlbumData: average.map { FirebaseAlbumData(artist: "A", avgRating: $0, createdAt: nil, ratingCount: 2, title: id) })
    }

    private func onboarding(historyPatience: Duration = .seconds(60)) -> OnboardingViewModel {
        OnboardingViewModel(getSettings: settings, setSettings: settings, onboarding: albums, search: search,
                            analytics: analytics, debounce: .zero, historyPatience: historyPatience, requestLogin: { [logins] in logins.count += 1 },
                            makeLogin: { [login, analytics] in
                                LoginPromptViewModel(reason: .onboarding, getLogin: login, setLogin: login, analytics: analytics,
                                                     crashLogger: CrashLogger(backend: NoCrashBackend()), onDismiss: $0)
                            }, onFinish: { [finishes] in finishes.count += 1 })
    }

    /// On the access step, for `player`.
    private func atAccess(_ player: MusicPlayer = .appleMusic) -> OnboardingViewModel {
        let viewModel = onboarding()
        viewModel.send(action: .start)
        viewModel.send(action: .choosePlayer(player))
        return viewModel
    }

    private func atAlbums(_ player: MusicPlayer = .appleMusic) async -> OnboardingViewModel {
        let viewModel = atAccess(player)
        viewModel.send(action: .connect)
        await viewModel.settled()
        return viewModel
    }

    /// Rating the albums of `ids`, all from the history.
    private func atRating(_ ids: [String]) async -> OnboardingViewModel {
        albums.recent = .success(ids.map { Self.album($0) })
        let viewModel = await atAlbums()
        ids.forEach { viewModel.send(action: .toggleAlbum(id: $0)) }
        viewModel.send(action: .rateAlbums)
        await viewModel.settled()
        return viewModel
    }

    // MARK: - Player and access

    @Test func `the first steps lead to why we ask for access`() {
        let viewModel = onboarding()
        #expect(viewModel.state.step == .welcome)

        viewModel.send(action: .start)
        #expect(viewModel.state.step == .player)
        viewModel.send(action: .choosePlayer(.spotify))

        #expect(viewModel.state.step == .access)
        #expect(viewModel.state.player == .spotify)
        #expect(backend.logged(.screenView(.onboarding, ["step": "access"])))
        #expect(backend.logged(.musicPlayerSelected(player: "spotify", mode: "onboarding")))
    }

    @Test func `someone with an account is asked to sign in`() async {
        let viewModel = onboarding()

        viewModel.send(action: .signIn)
        await viewModel.settled()

        #expect(logins.count == 1)
    }

    @Test(arguments: MusicPlayer.allCases)
    func `both players connect, are saved and show their own history`(player: MusicPlayer) async {
        albums.recent = .success([Self.album("r")])
        albums.known = [Self.album("k"), Self.album("r")]

        let viewModel = atAccess(player)
        viewModel.send(action: .connect)
        #expect(viewModel.state.isConnecting)
        await viewModel.settled()

        #expect(viewModel.state.step == .albums)
        #expect(!viewModel.state.isConnecting)
        #expect(settings.savedPlayers == [player])
        #expect(settings.spotifyConnectCount == (player == .spotify ? 1 : 0))
        #expect(albums.historyPlayers == [player])
        #expect(viewModel.state.recent.map(\.id) == ["r"])
        #expect(viewModel.state.known.map(\.id) == ["k"])
        #expect(!viewModel.state.isLoadingAlbums)
    }

    @Test func `spotify connected already is not asked again`() async {
        settings.spotifyAlreadyConnected = true

        let viewModel = await atAlbums(.spotify)

        #expect(viewModel.state.step == .albums)
        #expect(settings.spotifyConnectCount == 0)
    }

    @Test(arguments: [Result<Bool, StubError>.success(false), .failure(StubError())])
    func `spotify that fails can be left out, and is not saved as the player`(result: Result<Bool, StubError>) async {
        settings.spotifyConnect = result
        albums.known = [Self.album("k")]
        let viewModel = await atAlbums(.spotify)
        #expect(viewModel.state.step == .access)
        #expect(viewModel.state.failure == .spotify)

        viewModel.send(action: .continueWithoutHistory)
        await viewModel.settled()

        #expect(viewModel.state.step == .albums)
        #expect(viewModel.state.recent.isEmpty)
        #expect(viewModel.state.known.map(\.id) == ["k"])
        #expect(albums.historyPlayers.isEmpty)
        #expect(settings.savedPlayers.isEmpty)
    }

    @Test(arguments: [(Result<AppleMusicAccess, StubError>.success(.refused), false), (.success(.denied), true), (.failure(StubError()), false)])
    func `refused music access is no dead end`(result: Result<AppleMusicAccess, StubError>, offersSettings: Bool) async {
        settings.appleMusicConnect = result
        let viewModel = await atAlbums()
        #expect(viewModel.state.step == .access)
        #expect(viewModel.state.failure == .musicAccess(offersSettings: offersSettings))
        #expect(settings.savedPlayers.isEmpty)

        viewModel.send(action: .openSettings)
        #expect(backend.logged(.openSystemSettingsTap))
        viewModel.send(action: .continueWithoutMusic)
        await viewModel.settled()

        #expect(finishes.count == 1)
    }

    @Test func `a player that cannot be saved does not stop the user`() async {
        settings.failsToSavePlayer = true

        #expect(await atAlbums().state.step == .albums)
    }

    @Test func `the ways around a failure do nothing without one`() async {
        let viewModel = atAccess()

        viewModel.send(action: .continueWithoutHistory)
        viewModel.send(action: .continueWithoutMusic)
        await viewModel.settled()

        #expect(viewModel.state.step == .access)
        #expect(!viewModel.state.isConnecting)
        #expect(finishes.count == 0)
    }

    @Test func `a second tap while connecting is ignored, and so is back`() async {
        let viewModel = atAccess(.spotify)
        viewModel.send(action: .connect)
        viewModel.send(action: .connect)
        viewModel.send(action: .back)
        #expect(viewModel.state.step == .access)
        await viewModel.settled()

        #expect(settings.spotifyConnectCount == 1)
    }

    // MARK: - Albums

    @Test func `a history that cannot be read leaves the known albums`() async {
        albums.recent = .failure(StubError())
        albums.known = [Self.album("k")]

        let viewModel = await atAlbums()

        #expect(viewModel.state.recent.isEmpty)
        #expect(viewModel.state.known.map(\.id) == ["k"])
        #expect(!viewModel.state.isLoadingAlbums)
    }

    @Test func `a history that takes too long makes way for the known albums, and still shows if it comes`() async {
        albums.historyHangs = true
        albums.known = [Self.album("k"), Self.album("r")]
        let viewModel = onboarding(historyPatience: .milliseconds(1))
        viewModel.send(action: .start)
        viewModel.send(action: .choosePlayer(.appleMusic))
        viewModel.send(message: .connected(hasHistory: true))
        #expect(viewModel.state.isLoadingHistory)
        #expect(viewModel.state.isLoadingAlbums)

        for _ in 0..<200 where viewModel.state.isLoadingHistory || viewModel.state.isLoadingKnown {
            try? await Task.sleep(for: .milliseconds(5))
        }
        #expect(!viewModel.state.isLoadingAlbums)
        #expect(viewModel.state.known.map(\.id) == ["k", "r"])

        viewModel.send(message: .recentLoaded([Self.album("r")]))
        #expect(viewModel.state.recent.map(\.id) == ["r"])
        #expect(viewModel.state.known.map(\.id) == ["k"])
        viewModel.send(action: .back) // lets go of the history
    }

    @Test func `only the latest twelve albums are offered`() async {
        albums.recent = .success((0..<20).map { Self.album("\($0)") })

        #expect(await atAlbums().state.recent.count == 12)
    }

    @Test func `up to three albums can be picked, and a second tap lets go`() async {
        albums.recent = .success(["1", "2"].map { Self.album($0) })
        albums.known = ["3", "4"].map { Self.album($0) }
        let viewModel = await atAlbums()

        ["1", "3", "2", "4", "nope"].forEach { viewModel.send(action: .toggleAlbum(id: $0)) }
        #expect(viewModel.state.selected.map(\.id) == ["1", "3", "2"])
        #expect(!viewModel.state.canPickMore)

        viewModel.send(action: .toggleAlbum(id: "3"))
        #expect(!viewModel.state.isSelected("3"))
        viewModel.send(action: .toggleAlbum(id: "nope"))
        #expect(viewModel.state.selected.map(\.id) == ["1", "2"])
    }

    @Test func `an album from the search is picked and stays on the page`() async {
        search.albums = [Self.album("s").appleMusicAlbumData]
        let viewModel = await atAlbums()

        viewModel.send(action: .query(" ok "))
        #expect(viewModel.state.isSearching)
        await viewModel.settled()
        #expect(search.terms == ["ok"])
        #expect(viewModel.state.results.map(\.id) == ["s"])
        viewModel.send(action: .toggleAlbum(id: "s"))
        viewModel.send(action: .query(""))

        #expect(viewModel.state.results.isEmpty)
        #expect(!viewModel.state.isSearching)
        #expect(viewModel.state.found.map(\.id) == ["s"])
        #expect(viewModel.state.isSelected("s"))
    }

    @Test func `an answer for text typed past is dropped`() async {
        let viewModel = await atAlbums()
        viewModel.send(action: .query("new"))

        viewModel.send(message: .results(term: "old", [Self.album("o").appleMusicAlbumData]))

        #expect(viewModel.state.results.isEmpty)
        #expect(viewModel.state.isSearching)
    }

    @Test func `skipping the albums ends the onboarding`() async {
        let viewModel = await atAlbums()

        viewModel.send(action: .rateAlbums) // nothing picked: stays
        #expect(viewModel.state.step == .albums)
        viewModel.send(action: .skipAlbums)
        await viewModel.settled()

        #expect(finishes.count == 1)
    }

    // MARK: - Ratings

    @Test func `albums are rated one by one and wait on the device, newest first`() async {
        let viewModel = await atRating(["a", "b", "c"])
        #expect(viewModel.state.current?.id == "a")

        viewModel.send(action: .next) // not rated yet
        #expect(viewModel.state.rateIndex == 0)
        viewModel.send(action: .rate(8))
        viewModel.send(action: .next)
        viewModel.send(action: .rate(5))
        viewModel.send(action: .skipAlbum)
        #expect(viewModel.state.isLastAlbum)
        viewModel.send(action: .rate(9.5))
        viewModel.send(action: .next)
        await viewModel.settled()

        #expect(albums.savedRatings.map { $0.map(\.album.id) } == [["c", "a"]])
        #expect(albums.savedRatings.first?.map(\.rating) == [9.5, 8])
        #expect(viewModel.state.step == .save)
        #expect(viewModel.state.rated.map(\.userRating) == [8, 9.5])
        #expect(backend.logged(.rateAlbum(albumId: "a", rating: 8)))
    }

    @Test func `maybe later ends the onboarding`() async {
        let viewModel = await atRating(["a"])
        viewModel.send(action: .rate(8))
        viewModel.send(action: .next)
        await viewModel.settled()

        viewModel.login?.send(action: .maybeLater)
        for _ in 0..<200 where finishes.count == 0 { try? await Task.sleep(for: .milliseconds(5)) }

        #expect(finishes.count == 1)
    }

    // There is nothing to keep, so there is nothing to sign in for.
    @Test func `skipping every album ends without the sign-in`() async {
        let viewModel = await atRating(["a"])

        viewModel.send(action: .skipAlbum)
        await viewModel.settled()

        #expect(finishes.count == 1)
        #expect(viewModel.login == nil)
        #expect(albums.savedRatings.isEmpty)
    }

    @Test func `zero takes a rating back and an impossible one is ignored`() async {
        let viewModel = await atRating(["a"])

        viewModel.send(action: .rate(8))
        viewModel.send(action: .rate(7.3))
        #expect(viewModel.state.ratings == ["a": 8])
        viewModel.send(action: .rate(0))

        #expect(viewModel.state.ratings.isEmpty)
    }

    @Test func `the listeners' average is loaded only for albums without it`() async {
        albums.recent = .success([Self.album("a")])
        albums.known = [Self.album("k", average: 7)]
        albums.listeners = ["a": Self.album("a", average: 8.5)]
        let viewModel = await atAlbums()
        ["a", "k"].forEach { viewModel.send(action: .toggleAlbum(id: $0)) }

        viewModel.send(action: .rateAlbums)
        await viewModel.settled()

        #expect(albums.listenerLoads == ["a"])
        #expect(viewModel.state.selected.map { $0.firebaseAlbumData?.avgRating } == [8.5, 7])

        viewModel.send(message: .listenersLoaded(Self.album("gone", average: 1)))
        #expect(viewModel.state.selected.map(\.id) == ["a", "k"])
    }

    @Test func `albums that all have their average load nothing`() async {
        albums.known = [Self.album("k", average: 7)]
        let viewModel = await atAlbums()

        viewModel.send(action: .toggleAlbum(id: "k"))
        viewModel.send(action: .rateAlbums)
        await viewModel.settled()

        #expect(albums.listenerLoads.isEmpty)
    }

    // MARK: - Back

    @Test func `back walks the steps in reverse and keeps the ratings`() async {
        let viewModel = await atRating(["a", "b"])
        viewModel.send(action: .rate(8))
        viewModel.send(action: .next)

        viewModel.send(action: .back)
        #expect(viewModel.state.current?.id == "a")
        #expect(viewModel.state.ratings == ["a": 8])
        viewModel.send(action: .back)
        #expect(viewModel.state.step == .albums)
        #expect(viewModel.state.selected.count == 2)
        viewModel.send(action: .back)
        #expect(viewModel.state.step == .player)
        #expect(viewModel.state.selected.isEmpty)
        #expect(viewModel.state.player == .appleMusic)
        viewModel.send(action: .choosePlayer(.spotify))
        viewModel.send(action: .back)
        #expect(viewModel.state.step == .player)
        viewModel.send(action: .back)
        viewModel.send(action: .back)

        #expect(viewModel.state.step == .welcome)
    }

    @Test func `albums that arrive after going back are dropped`() async {
        albums.recent = .success([Self.album("a")])
        let viewModel = atAccess()
        viewModel.send(message: .connected(hasHistory: true))

        viewModel.send(action: .back)
        await viewModel.settled()

        #expect(viewModel.state.step == .player)
        #expect(viewModel.state.recent.isEmpty)
    }

    @Test func `an action of another step is ignored`() {
        let viewModel = onboarding()

        for action in [OnboardingViewModel.Action.connect, .rateAlbums, .rate(8), .next, .skipAlbum, .choosePlayer(.spotify)] {
            viewModel.send(action: action)
        }

        #expect(viewModel.state == OnboardingViewModel.State())
    }

    // MARK: - Node

    @Test func `the node lists every action and they reach the view model`() async {
        albums.recent = .success([Self.album("a")])
        let viewModel = onboarding()
        let node = IntrospectionSession(root: viewModel)
        #expect(node.handle("ls").hasPrefix("Onboarding\n"))
        #expect(node.handle("ls").hasSuffix("actions Start, HaveAccount, Back, ChoosePlayer {player}, Connect, "
            + "ContinueWithoutHistory, ContinueWithoutMusic, OpenSettings, ToggleAlbum {id}, Query {text}, RateAlbums, "
            + "SkipAlbums, Rate {rating}, Next, SkipAlbum"))

        for command in ["HaveAccount", "Start", #"ChoosePlayer {"player":"spotify"}"#, "Back", #"ChoosePlayer {"player":"appleMusic"}"#,
                        "ContinueWithoutHistory", "ContinueWithoutMusic", "OpenSettings", "Connect",
                        #"Query {"text":"x"}"#, #"ToggleAlbum {"id":"a"}"#, "RateAlbums", "SkipAlbum", "SkipAlbums",
                        #"Rate {"rating":8}"#, "Next"] {
            #expect(node.handle("do \(command)") == "ok")
            await viewModel.settled()
        }

        #expect(logins.count == 1)
        #expect(search.terms == ["x"])
        #expect(finishes.count == 1) // SkipAlbum on the only album
        #expect(viewModel.state.step == .save)
        #expect(node.handle("ls").hasPrefix("LoginPrompt\n"))
    }
}
