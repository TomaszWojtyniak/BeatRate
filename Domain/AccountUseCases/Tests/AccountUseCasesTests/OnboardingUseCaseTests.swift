import CoreApp
import Foundation
import Models
import Testing
@testable import AccountUseCases

@MainActor
struct OnboardingUseCaseTests {
    private let account = StubAccountRepository()
    private let home = StubHomeRepository()
    private let userDefaults = UserDefaultsManager(defaults: UserDefaults(suiteName: FileManager.default.temporaryDirectory.appending(path: "OnboardingUseCaseTests.\(UUID())").path)!)

    private func useCase(known: [String] = []) -> OnboardingUseCase {
        OnboardingUseCase(accountRepository: account, homeRepository: home, userDefaults: userDefaults, knownAlbumIds: known)
    }

    private static func album(_ id: String) -> AlbumModel {
        AlbumModel(id: id, appleMusicAlbumData: AppleMusicAlbumData(id: id, title: id, artist: "A", coverUrl: nil, releaseDate: nil, genre: nil), firebaseAlbumData: nil)
    }

    @Test func `known albums keep their order and skip what the catalog lacks`() async {
        home.cachedAlbums = ["b": Self.album("b")]
        home.remoteAlbums = ["a": Self.album("a")]

        #expect(await useCase(known: ["a", "gone", "b"]).knownAlbums().map(\.id) == ["a", "b"])
    }

    @Test func `the history comes from the chosen player`() async throws {
        account.recentlyListened = [Self.album("r")]

        #expect(try await useCase().recentlyListened(on: .spotify).map(\.id) == ["r"])
        #expect(account.requestedPlayers == [.spotify])
    }

    @Test func `an album that cannot be loaded has no listeners' average`() async {
        home.remoteAlbums = ["a": Self.album("a")]

        #expect(await useCase().ratedByListeners(albumId: "a")?.id == "a")
        #expect(await useCase().ratedByListeners(albumId: "b") == nil)
    }

    @Test func `ratings wait on the device`() async {
        let ratings = [GuestRating(album: Self.album("a").appleMusicAlbumData, rating: 8.5)]

        await useCase().saveRatings(ratings)

        #expect(userDefaults.guestRatings == ratings)
    }

    @Test func `home shelves hold ten albums`() async {
        account.recentlyListened = [Self.album("r")]
        account.rated = [Self.album("x")]

        let shelves = await GetHomeShelvesUseCase(accountRepository: account).fetchShelves(for: .appleMusic)

        #expect(shelves.unrated?.map(\.id) == ["r"])
        #expect(shelves.rated?.map(\.id) == ["x"])
        #expect(account.shelfLimits == [10])
    }

    @Test func `no known album is listed twice`() {
        #expect(Set(KnownAlbums.ids).count == KnownAlbums.ids.count)
    }
}
