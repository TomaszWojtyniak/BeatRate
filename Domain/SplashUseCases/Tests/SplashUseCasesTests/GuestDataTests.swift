import CoreApp
import Models
import MusicRepository
import Testing
@testable import SplashUseCases

@MainActor
struct GuestDataTests {
    private let harness = SplashTestHarness()

    private static func rating(_ id: String, _ value: Double) -> GuestRating {
        GuestRating(album: AppleMusicAlbumData(id: id, title: "Title \(id)", artist: "A", coverUrl: nil, releaseDate: nil, genre: nil), rating: value)
    }

    @Test func `a guest's data stays where it is until they sign in`() async {
        harness.defaults.guestRatings = [Self.rating("a", 8)]
        harness.defaults.setMainMusicPlayer(.spotify, for: UserDefaultsManager.guestId)

        await harness.useCase.adoptGuestData()

        #expect(harness.defaults.guestRatings.count == 1)
        #expect(harness.home.savedRatings.isEmpty)
        #expect(await harness.useCase.hydrateMainMusicPlayer())
        #expect(harness.player.current == .spotify)
    }

    @Test func `signing in uploads the ratings in the order they were given`() async {
        harness.signIn()
        harness.defaults.guestRatings = [Self.rating("b", 6), Self.rating("a", 8)]

        await harness.useCase.adoptGuestData()

        #expect(harness.home.savedRatings.map(\.albumId) == ["a", "b"])
        #expect(harness.home.savedRatings.map(\.rating) == [8, 6])
        #expect(harness.home.savedRatings.first?.title == "Title a")
        #expect(harness.defaults.guestRatings.isEmpty)
    }

    @Test func `a rating the account already has wins`() async {
        harness.signIn()
        harness.home.userRating = 3
        harness.defaults.guestRatings = [Self.rating("a", 8)]

        await harness.useCase.adoptGuestData()

        #expect(harness.home.savedRatings.isEmpty)
        #expect(harness.defaults.guestRatings.isEmpty)
    }

    @Test func `a rating that fails to upload waits for the next launch`() async {
        harness.signIn()
        harness.home.failingSaves = ["a"]
        harness.defaults.guestRatings = [Self.rating("b", 6), Self.rating("a", 8)]

        await harness.useCase.adoptGuestData()

        #expect(harness.home.savedRatings.map(\.albumId) == ["b"])
        #expect(harness.defaults.guestRatings == [Self.rating("a", 8)])
    }

    @Test func `the guest's player and connections move to the profile and the rest of it stays`() async throws {
        harness.signIn()
        harness.loginUseCases.profiles = ["u": FirebaseUserProfile(email: "a@b.c", firstName: "Ann", lastName: nil, mainMusicPlayer: "appleMusic")]
        harness.defaults.setMainMusicPlayer(.spotify, for: UserDefaultsManager.guestId)

        await harness.useCase.adoptGuestData()

        #expect(harness.player.current == .spotify)
        #expect(harness.defaults.mainMusicPlayer(for: "u") == .spotify)
        #expect(harness.defaults.mainMusicPlayer(for: UserDefaultsManager.guestId) == nil)
        let saved = try #require(harness.login.savedProfiles.first?.profile)
        #expect(saved.mainMusicPlayer == "spotify")
        #expect(saved.hasSpotifyConnection == true)
        #expect(saved.hasAppleMusicSubscription == true)
        #expect(saved.email == "a@b.c")
    }

    @Test func `without connections the profile keeps the ones it had`() async {
        harness.signIn()
        harness.music.authorization = MusicAuthorizationInfo(isAuthorized: false, hasSubscription: false)
        harness.music.storedSpotifySession = false
        harness.loginUseCases.profiles = ["u": FirebaseUserProfile(email: nil, firstName: nil, lastName: nil, hasAppleMusicSubscription: true, hasSpotifyConnection: true)]
        harness.defaults.setMainMusicPlayer(.appleMusic, for: UserDefaultsManager.guestId)

        await harness.useCase.adoptGuestData()

        #expect(harness.login.savedProfiles.first?.profile.hasAppleMusicSubscription == true)
        #expect(harness.login.savedProfiles.first?.profile.hasSpotifyConnection == true)
    }

    // Saving over a profile that could not be read would wipe the name and email in it.
    @Test func `an unreadable profile is left alone and the device keeps the player`() async {
        harness.signIn()
        harness.loginUseCases.failsToReadProfile = true
        harness.defaults.setMainMusicPlayer(.spotify, for: UserDefaultsManager.guestId)

        await harness.useCase.adoptGuestData()

        #expect(harness.login.savedProfiles.isEmpty)
        #expect(harness.player.current == .spotify)
    }
}
