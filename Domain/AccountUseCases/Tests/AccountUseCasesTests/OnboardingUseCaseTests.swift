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

    private func ids(_ albums: AsyncStream<AlbumModel>) async -> Set<String> {
        var ids: Set<String> = []
        for await album in albums { ids.insert(album.id) }
        return ids
    }

    @Test func `known albums skip what the catalog lacks`() async {
        home.cachedAlbums = ["b": Self.album("b")]
        home.remoteAlbums = ["a": Self.album("a")]

        #expect(await ids(useCase(known: ["a", "gone", "b"]).knownAlbums()) == ["a", "b"])
    }

    @Test func `a known album that never answers does not hold up the others`() async {
        let known = (0..<10).map(String.init)
        home.remoteAlbums = Dictionary(uniqueKeysWithValues: known.map { ($0, Self.album($0)) })
        home.hangingAlbumId = "0"
        var loaded: Set<String> = []

        for await album in await useCase(known: known).knownAlbums() {
            loaded.insert(album.id)
            if loaded.count == 9 { break }
        }

        #expect(loaded == Set(known.dropFirst()))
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
