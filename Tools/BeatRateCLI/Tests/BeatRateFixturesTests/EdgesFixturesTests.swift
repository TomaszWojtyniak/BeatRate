import Composition
import FirebaseService
import FirebaseServiceFakes
import Foundation
import Models
import SplashUseCases
import Testing
@testable import BeatRateFixtures

struct EdgesFixturesTests {
    @Test func `the device section seeds keychain, login row, firebase session and defaults`() async throws {
        let graph = Graph(edges: try await .fixtures(try fixtures(Sample.signedIn)))

        #expect(await graph.getSplash.isUserLoggedIn())
        #expect(await graph.getSplash.areCredentialsValid())
        #expect(graph.analytics.consent == true)
        #expect(await graph.getSplash.hydrateMainMusicPlayer())
        #expect(graph.players.current == .appleMusic)
    }

    @Test func `an empty fixture is a fresh guest install`() async throws {
        let graph = Graph(edges: try await .fixtures(try fixtures("{}")))

        #expect(await graph.getSplash.isUserLoggedIn() == false)
        #expect(graph.analytics.consent == nil)
        #expect(graph.retryDelay == .zero)
    }

    @Test(arguments: [("authorized", true), ("revoked", false), ("notFound", false), ("transferred", false)])
    func `the apple id state comes from the fixture`(state: String, isValid: Bool) async throws {
        let graph = Graph(edges: try await .fixtures(try fixtures(Sample.signedIn, #"{"device":{"appleIDState":"\#(state)"}}"#)))

        #expect(await graph.getSplash.areCredentialsValid() == isValid)
    }

    @Test func `the retry delay comes from the timing section`() async throws {
        let edges = try await Edges.fixtures(try fixtures(#"{"timing":{"retryDelayMs":300}}"#))

        #expect(edges.retryDelay == .milliseconds(300))
    }

    @Test func `music access starts undecided and the request answers from the fixture`() async throws {
        let edges = try await Edges.fixtures(try fixtures(#"{"music":{"authorization":"notDetermined","answer":"denied"}}"#))

        #expect(await edges.musicKit.isAuthorizationDetermined() == false)
        #expect(await edges.musicKit.requestMusicAuthorization().status == .denied)
        #expect(await edges.musicKit.isAuthorizationDetermined())
        #expect(await edges.musicKit.isAuthorized() == false)
    }

    @Test func `an authorized fixture grants access with the subscription it names`() async throws {
        let edges = try await Edges.fixtures(try fixtures(#"{"music":{"subscription":true}}"#))

        let result = await edges.musicKit.requestMusicAuthorization()
        #expect(result.status == .authorized)
        #expect(result.hasSubscription)
        #expect(await edges.musicKit.isAuthorized())
    }

    @Test func `refused access has no subscription`() async throws {
        let edges = try await Edges.fixtures(try fixtures(#"{"music":{"authorization":"notDetermined","answer":"denied","subscription":true}}"#))

        #expect(await edges.musicKit.requestMusicAuthorization().hasSubscription == false)
    }

    @Test func `an album in the music section is returned`() async throws {
        let edges = try await Edges.fixtures(try fixtures(#"{"music":{"albums":{"1440935467":\#(Sample.discoveryAlbum)}}}"#))

        let album = try await edges.musicKit.fetchAlbumData(by: "1440935467")
        #expect(album?.title == "Discovery")
        #expect(album?.artist == "Daft Punk")
    }

    @Test func `an artist is found by id and through one of their albums`() async throws {
        let artist = #"{"id":"5468295","name":"Daft Punk","imageUrl":null,"genres":[],"appleMusicUrl":null,"albums":[\#(Sample.discoveryAlbum)]}"#
        let edges = try await Edges.fixtures(try fixtures(
            #"{"music":{"artists":{"5468295":\#(artist)},"albumArtists":{"1440935467":"5468295"}}}"#))

        #expect(try await edges.musicKit.fetchArtistData(byId: "5468295")?.name == "Daft Punk")
        #expect(try await edges.musicKit.fetchArtistData(forAlbumId: "1440935467")?.albums?.first?.title == "Discovery")
    }

    @Test func `a search answers from the music section by its term`() async throws {
        let edges = try await Edges.fixtures(try fixtures(
            #"{"music":{"search":{"daft":{"albums":[\#(Sample.discoveryAlbum)],"artists":[]}}}}"#))

        let results = try await edges.musicKit.search(searchTerm: "daft")
        #expect(results.albums.map(\.title) == ["Discovery"])
        #expect(results.artists.isEmpty)
    }

    @Test func `the cli test token signs in as u1 and any other token is refused`() async throws {
        let edges = try await Edges.fixtures(try fixtures(#"{}"#))

        await #expect(throws: FakeAuthError.notScripted) {
            try await edges.firebaseAuth.signIn(idToken: "real", rawNonce: "n", fullName: nil)
        }
        let signIn = try await edges.firebaseAuth.signIn(idToken: "cli-test-token", rawNonce: "n", fullName: nil)

        #expect(signIn.userId == "u1")
        #expect(await edges.firebaseAuth.currentUserId() == "u1")
    }

    @Test func `the cli test token re-authenticates and deletes the signed in user`() async throws {
        let edges = try await Edges.fixtures(try fixtures(Sample.signedIn))

        await #expect(throws: FakeAuthError.notScripted) {
            try await edges.firebaseAuth.reauthenticate(idToken: "real", rawNonce: "n", fullName: nil)
        }
        try await edges.firebaseAuth.reauthenticate(idToken: "cli-test-token", rawNonce: "n", fullName: nil)
        try await edges.firebaseAuth.deleteCurrentUser()

        #expect(await edges.firebaseAuth.currentUserId() == nil)
    }

    @Test func `recently played albums come from the music section in order`() async throws {
        let edges = try await Edges.fixtures(try fixtures(#"{"music":{"recentlyPlayed":[\#(Sample.discoveryAlbum)]}}"#))

        let albums = try await edges.musicKit.fetchRecentlyPlayedAlbums()
        #expect(albums.map(\.title) == ["Discovery"])
    }

    @Test func `album data is refused while music access is not authorized`() async throws {
        let edges = try await Edges.fixtures(try fixtures(
            #"{"music":{"authorization":"denied","albums":{"1440935467":\#(Sample.discoveryAlbum)}}}"#))

        await #expect(throws: FakeMusicKitError.notAuthorized) { try await edges.musicKit.fetchAlbumData(by: "1440935467") }
    }

    @Test func `the db section is the tree the service reads`() async throws {
        let edges = try await Edges.fixtures(try fixtures(#"{"db":{"albums":{"1":{"title":"Discovery"}}}}"#))

        let node = try await edges.database.read("albums/1/title")
        #expect(node.raw as? String == "Discovery")
    }

    @Test func `the write delay holds back only writes`() async throws {
        // A delay far above a read's cost: a shared CI machine took over 50 ms for the read alone.
        let edges = try await Edges.fixtures(try fixtures(#"{"dbWriteDelayMs":500}"#))
        let clock = ContinuousClock()

        let start = clock.now
        _ = try await edges.database.read("sections")
        #expect(clock.now - start < .milliseconds(500))
        try await edges.database.write(DatabaseValue("x"), to: "albums/1")
        #expect(clock.now - start >= .milliseconds(500))
    }

    @Test func `failing db paths throw and the delay holds each call back`() async throws {
        let edges = try await Edges.fixtures(try fixtures(
            #"{"dbFailures":{"reads":["sections"],"writes":["albums/1"]},"dbDelayMs":50}"#))
        let clock = ContinuousClock()

        let start = clock.now
        await #expect(throws: FakeDatabaseError(path: "sections")) { try await edges.database.read("sections") }
        #expect(clock.now - start >= .milliseconds(50))
        await #expect(throws: FakeDatabaseError(path: "albums/1")) {
            try await edges.database.write(DatabaseValue("x"), to: "albums/1")
        }
    }
}
