import AccountRepository
import Foundation
import HomeRepository
import Models

struct StubError: Error {}

/// Main-actor class because the protocol inherits its package's default
/// main-actor isolation.
@MainActor
final class StubAccountRepository: AccountRepositoryProtocol {
    var rated: [AlbumModel] = []
    var recentlyListened: [AlbumModel] = []
    var favorites: [AlbumModel] = []
    private(set) var requestedPlayers: [MusicPlayer?] = []
    private(set) var savedFavorites: [[String]] = []

    func getUserRatedAlbums() async throws -> [AlbumModel] { rated }

    func getRecentlyListenedAlbums(for player: MusicPlayer) async throws -> [AlbumModel] {
        requestedPlayers.append(player)
        return recentlyListened
    }

    func getAlbumSections(recentlyListenedFor player: MusicPlayer?) async throws -> (rated: [AlbumModel]?, recentlyListened: [AlbumModel]?) {
        requestedPlayers.append(player)
        return (rated, recentlyListened)
    }

    private(set) var shelfLimits: [Int] = []
    func getUnratedAlbums(for player: MusicPlayer?, limit: Int, refresh: Bool) async -> [AlbumModel]? {
        shelfLimits.append(limit)
        return recentlyListened
    }

    func getFavoriteAlbums() async throws -> [AlbumModel] { favorites }

    func setFavoriteAlbums(albumIds: [String]) async throws {
        savedFavorites.append(albumIds)
    }
}

/// Knows some albums from the cache and some only from the catalog.
@MainActor
final class StubHomeRepository: HomeRepositoryProtocol {
    var cachedAlbums: [String: AlbumModel] = [:]
    var remoteAlbums: [String: AlbumModel] = [:]
    /// The catalog never answers for this one, until the caller gives up.
    var hangingAlbumId: String?

    func getCachedAlbum(albumId: String) async throws -> AlbumModel? { cachedAlbums[albumId] }
    func fetchAndCacheAlbum(albumId: String) async throws -> AlbumModel {
        if albumId == hangingAlbumId { try await Task.sleep(for: .seconds(60)) }
        guard let album = remoteAlbums[albumId] else { throw StubError() }
        return album
    }
    func fetchHomeSections() async throws -> [HomeSection] { [] }
    func getUserRating(albumId: String) async throws -> Double? { nil }
    func saveAlbumRating(albumId: String, rating: Double, albumMetadata: (artist: String, title: String)?) async throws {}
    func getFirebaseAlbumData(albumId: String) async throws -> FirebaseAlbumData? { nil }
    func ratedAlbumIds() async -> Set<String>? { [] }
    func invalidateUserCache() async {}
}
