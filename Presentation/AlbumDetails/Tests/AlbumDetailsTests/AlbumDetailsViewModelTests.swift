import Analytics
import CoreApp
import Foundation
import IntrospectionKit
import Models
import Testing
@testable import AlbumDetails

struct AlbumDetailsViewModelTests {
    private let useCases = StubAlbumUseCases()
    private let analytics: AnalyticsManager
    private let backend: StubAnalyticsBackend
    private let artists = OpenedArtists()

    init() {
        (analytics, backend) = makeAnalytics()
    }

    private func viewModel(_ source: AlbumDetailsViewModel.Source = .album(Fixture.album()), isLoggedIn: Bool = true,
                           player: MusicPlayer? = nil) -> (AlbumDetailsViewModel, SessionManager) {
        let (session, players) = makeSession(isLoggedIn: isLoggedIn, player: player)
        let viewModel = AlbumDetailsViewModel(source: source, details: useCases, albumById: useCases, session: session,
                                              players: players, analytics: analytics,
                                              requestLogin: { [artists] in artists.logins.append($0) },
                                              openArtist: { [artists] in artists.albumIds.append($0) })
        return (viewModel, session)
    }

    private func ready(rating: Double? = nil, isLoggedIn: Bool = true) async -> AlbumDetailsViewModel {
        useCases.userRating = .success(rating)
        let (viewModel, _) = viewModel(isLoggedIn: isLoggedIn)
        await viewModel.settled()
        return viewModel
    }

    // MARK: Loading

    @Test func `an album opened by id loads before its rating`() async {
        useCases.albumById = .success(Fixture.album())
        useCases.userRating = .success(6)
        let (viewModel, _) = viewModel(.albumId("a"))
        #expect(viewModel.state.phase == .loading)
        #expect(viewModel.state.albumId == "a")

        await viewModel.settled()

        #expect(viewModel.state.phase == .ready)
        #expect(viewModel.state.album?.id == "a")
        #expect(viewModel.state.myRating == 6)
    }

    @Test func `a failed album load shows the failure and retry logs and loads again`() async {
        let (viewModel, _) = viewModel(.albumId("a"))
        await viewModel.settled()
        #expect(viewModel.state.phase == .failed)

        useCases.albumById = .success(Fixture.album())
        viewModel.send(action: .retry)
        #expect(viewModel.state.phase == .loading)
        await viewModel.settled()

        #expect(viewModel.state.phase == .ready)
        #expect(backend.logged(.retryTap(screen: .albumDetails)))
    }

    @Test func `retry outside a failure is ignored`() async {
        let viewModel = await ready()

        viewModel.send(action: .retry)

        #expect(viewModel.state.phase == .ready)
        #expect(backend.events.isEmpty)
    }

    @Test func `a stored rating shows on the stars once loaded`() async {
        let viewModel = await ready(rating: 7)

        #expect(viewModel.state.hasLoadedRating)
        #expect(viewModel.state.myRating == 7)
        #expect(viewModel.state.savedRating == 7)
    }

    @Test func `a rating that cannot be read leaves the stars empty and ready`() async {
        useCases.userRating = .failure(StubError())
        let (viewModel, _) = viewModel()
        await viewModel.settled()

        #expect(viewModel.state.hasLoadedRating)
        #expect(viewModel.state.myRating == 0)
    }

    @Test func `missing tracks are fetched once`() async {
        useCases.fullAlbum = .success(Fixture.album(tracks: [Fixture.track(1)]))
        let viewModel = await ready()

        #expect(viewModel.state.album?.appleMusicAlbumData.tracks?.count == 1)
        #expect(useCases.fullAlbumCount == 1)
    }

    @Test func `an album fetched without tracks still shows, without a tracklist`() async {
        useCases.fullAlbum = .success(Fixture.album(avgRating: 5))
        let viewModel = await ready()

        #expect(viewModel.state.album?.firebaseAlbumData?.avgRating == 5)
        #expect(viewModel.state.album?.appleMusicAlbumData.tracks == nil)
    }

    @Test func `an album with tracks is not fetched again`() async {
        let (viewModel, _) = viewModel(.album(Fixture.album(tracks: [Fixture.track(1)])))
        await viewModel.settled()

        #expect(useCases.fullAlbumCount == 0)
    }

    // MARK: Rating

    @Test func `rating before the stored rating loads is ignored`() async {
        let (viewModel, _) = viewModel()
        var state = viewModel.state
        state.hasLoadedRating = false

        viewModel.update(state: &state, message: .viewAction(.rate(8)))

        #expect(state.myRating == 0)
        #expect(state.saves == 0)
    }

    @Test func `the same rating again does not save`() async {
        let viewModel = await ready(rating: 7)

        viewModel.send(action: .rate(7))
        await viewModel.settled()

        #expect(useCases.savedRatings.isEmpty)
    }

    @Test func `a new rating saves it with the album's artist and title`() async {
        let viewModel = await ready()

        viewModel.send(action: .rate(8.5))
        #expect(viewModel.state.myRating == 8.5)
        await viewModel.settled()

        #expect(useCases.savedRatings.map(\.rating) == [8.5])
        #expect(useCases.savedRatings.first?.artist == "Frank Ocean")
        #expect(useCases.savedRatings.first?.title == "Blonde")
        #expect(viewModel.state.savedRating == 8.5)
        #expect(backend.logged(.rateAlbum(albumId: "a", rating: 8.5)))
    }

    @Test func `zero removes the rating`() async {
        let viewModel = await ready(rating: 7)

        viewModel.send(action: .rate(0))
        await viewModel.settled()

        #expect(useCases.savedRatings.map(\.rating) == [0])
        #expect(viewModel.state.savedRating == 0)
    }

    @Test func `a failed save puts the stars back`() async {
        useCases.failingRatings = [9]
        let viewModel = await ready(rating: 7)

        viewModel.send(action: .rate(9))
        await viewModel.settled()

        #expect(viewModel.state.myRating == 7)
        #expect(viewModel.state.savedRating == 7)
    }

    @Test func `an older failed save does not roll back a newer rating`() async {
        useCases.failingRatings = [8]
        let viewModel = await ready()

        viewModel.send(action: .rate(8))
        viewModel.send(action: .rate(6))
        await viewModel.settled()

        #expect(viewModel.state.myRating == 6)
        #expect(viewModel.state.savedRating == 6)
    }

    @Test func `a newer failed save rolls back to the older one that succeeded`() async {
        useCases.failingRatings = [6]
        let viewModel = await ready()

        viewModel.send(action: .rate(8))
        viewModel.send(action: .rate(6))
        await viewModel.settled()

        #expect(viewModel.state.myRating == 8)
        #expect(viewModel.state.savedRating == 8)
    }

    @Test func `a saved rating shows the album's new average`() async {
        useCases.updatedAlbum = .success(Fixture.album(avgRating: 9))
        let viewModel = await ready()

        viewModel.send(action: .rate(10))
        await viewModel.settled()

        #expect(viewModel.state.album?.firebaseAlbumData?.avgRating == 9)
    }

    @Test(arguments: [11, -1, 0.3])
    func `ratings outside the scale are ignored`(rating: Double) async {
        let viewModel = await ready()

        viewModel.send(action: .rate(rating))
        await viewModel.settled()

        #expect(viewModel.state.myRating == 0)
        #expect(useCases.savedRatings.isEmpty)
    }

    @Test func `a guest tapping the stars is asked to sign in for rating`() async {
        useCases.userRating = .success(nil)
        let (viewModel, _) = viewModel(isLoggedIn: false)
        await viewModel.settled()

        viewModel.send(action: .rate(5))
        await viewModel.settled()

        #expect(artists.logins == [.rating])
        #expect(useCases.savedRatings.isEmpty)
        #expect(viewModel.state.myRating == 0)
        #expect(backend.logged(.rateLoginRequiredTap(albumId: "a")))
    }

    @Test func `signing in on the album shows the play button and loads the rating`() async {
        useCases.userRating = .success(nil)
        let (viewModel, session) = viewModel(isLoggedIn: false)
        await viewModel.settled()
        #expect(viewModel.state.playUrl == nil)

        useCases.userRating = .success(4)
        session.update(isLoggedIn: true)
        viewModel.sessionChanged(isLoggedIn: true)
        #expect(!viewModel.state.hasLoadedRating)
        await viewModel.settled()

        #expect(viewModel.state.isLoggedIn)
        #expect(viewModel.state.playUrl == URL(string: "https://music.apple.com/album/1"))
        #expect(viewModel.state.myRating == 4)
    }

    @Test func `signing out hides the play button and the same state again changes nothing`() async {
        let viewModel = await ready(rating: 3)

        viewModel.sessionChanged(isLoggedIn: true)
        #expect(viewModel.state.hasLoadedRating)
        viewModel.sessionChanged(isLoggedIn: false)

        #expect(!viewModel.state.isLoggedIn)
        #expect(viewModel.state.playUrl == nil)
    }

    @Test(arguments: [
        (MusicPlayer.spotify, true, SpotifyLink.search(title: "Blonde", artist: "Frank Ocean")),
        (.appleMusic, true, URL(string: "https://music.apple.com/album/1")),
        (nil, true, URL(string: "https://music.apple.com/album/1")),
        (.appleMusic, false, nil),
    ] as [(MusicPlayer?, Bool, URL?)])
    func `play links follow the player and need an account`(player: MusicPlayer?, isLoggedIn: Bool, url: URL?) async {
        let (viewModel, _) = viewModel(isLoggedIn: isLoggedIn, player: player)
        await viewModel.settled()

        #expect(viewModel.state.player == player)
        #expect(viewModel.state.playUrl == url)
    }

    // The player is restored after the sign-in, by the splash or the picker, and can change
    // in Settings while the album stays open.
    @Test func `a player that changes later moves the play link to it`() async {
        let viewModel = await ready()

        viewModel.playerChanged(.spotify)
        viewModel.send(action: .play)

        #expect(viewModel.state.player == .spotify)
        #expect(viewModel.state.playUrl == SpotifyLink.search(title: "Blonde", artist: "Frank Ocean"))
        #expect(backend.logged(.openInPlayerTap(player: "spotify", albumId: "a")))
    }

    // MARK: Taps

    @Test func `opening the artist logs the tap and opens the artist of this album`() async {
        let viewModel = await ready()

        viewModel.send(action: .openArtist)
        await viewModel.settled()

        #expect(artists.albumIds == ["a"])
        #expect(backend.logged(.albumArtistTap(albumId: "a")))
    }

    @Test func `the artist of an album still loading is ignored`() async {
        let (viewModel, _) = viewModel(.albumId("a"))

        viewModel.send(action: .openArtist)
        await viewModel.settled()

        #expect(artists.albumIds.isEmpty)
    }

    @Test func `toggling the tracklist and play are logged`() async {
        let (viewModel, _) = viewModel(player: .spotify)
        await viewModel.settled()

        viewModel.send(action: .toggleTracklist(expanded: true))
        viewModel.send(action: .play)

        #expect(backend.logged(.tracklistToggle(expanded: true)))
        #expect(backend.logged(.openInPlayerTap(player: "spotify", albumId: "a")))
    }

    @Test func `the node lists every action and they reach the view model`() async {
        let viewModel = await ready()
        let session = IntrospectionSession(root: viewModel)

        #expect(session.handle("ls").hasPrefix("AlbumDetails\n"))
        #expect(session.handle("ls").hasSuffix("actions Rate {rating}, OpenArtist, ToggleTracklist {expanded}, Play, Retry"))
        #expect(session.handle(#"do Rate {"rating":6}"#) == "ok")
        #expect(session.handle("do OpenArtist") == "ok")
        #expect(session.handle(#"do ToggleTracklist {"expanded":false}"#) == "ok")
        #expect(session.handle("do Play") == "ok")
        #expect(session.handle("do Retry") == "ok")
        await viewModel.settled()

        #expect(viewModel.state.savedRating == 6)
        #expect(artists.albumIds == ["a"])
        #expect(backend.logged(.tracklistToggle(expanded: false)))
    }
}
