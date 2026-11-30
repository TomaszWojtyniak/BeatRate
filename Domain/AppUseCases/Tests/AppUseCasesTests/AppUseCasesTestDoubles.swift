import Foundation
import Models
import MusicRepository
import SpotifyService

struct StubError: Error {}

/// Answers only whether Apple Music access is granted; nothing else is called here.
/// Main-actor because the protocol inherits its package's default isolation.
final class StubMusicRepository: MusicRepositoryProtocol {
    let isAuthorized: Bool

    init(isAuthorized: Bool) {
        self.isAuthorized = isAuthorized
    }

    func isAppleMusicAuthorized() async -> Bool { isAuthorized }

    func requestMusicAuthorization() async -> MusicAuthorizationInfo { fatalError("not used") }
    func requestSpotifyAuthorization() async throws -> SpotifyAuthorizationInfo { throw StubError() }
    func fetchRecentlyListenedAlbums(for player: MusicPlayer) async throws -> [AppleMusicAlbumData] { [] }
    func hasStoredSpotifySession() async -> Bool { false }
    func verifySpotifyConnection() async -> SpotifyConnectionState { .notConnected }
    func isMusicKitAuthorizationDetermined() async -> Bool { true }
    func getAlbumDataById(_ id: String) async throws -> AppleMusicAlbumData { throw StubError() }
    func getArtistData(byId artistId: String) async throws -> AppleMusicArtistData { throw StubError() }
    func getArtistData(forAlbumId albumId: String) async throws -> AppleMusicArtistData { throw StubError() }
    func search(searchTerm: String) async throws -> MusicSearchResults { throw StubError() }
}
