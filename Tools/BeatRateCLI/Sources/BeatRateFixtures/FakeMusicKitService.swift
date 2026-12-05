import Foundation
import Models
import MusicKitService

nonisolated public enum FakeMusicKitError: Error, Equatable {
    /// MusicKit answers catalog calls only once access is granted.
    case notAuthorized
    case noFixture
}

/// MusicKit from the `music` fixture section: the access status before and after the
/// system prompt, and the albums and artists the catalog knows (`albumArtists` maps an
/// album to its artist). A catalog call without a fixture is a network violation.
public actor FakeMusicKitService: MusicKitServiceProtocol {
    private var status: MusicAccessStatus
    private let answer: MusicAccessStatus
    private let hasSubscription: Bool
    private let albums: [String: AppleMusicAlbumData]
    private let artists: [String: AppleMusicArtistData]
    private let albumArtists: [String: String]
    private let searches: [String: MusicSearchResults]
    private let recentlyPlayed: [AppleMusicAlbumData]?

    init(status: MusicAccessStatus, answer: MusicAccessStatus, hasSubscription: Bool, albums: [String: AppleMusicAlbumData],
         artists: [String: AppleMusicArtistData] = [:], albumArtists: [String: String] = [:],
         searches: [String: MusicSearchResults] = [:], recentlyPlayed: [AppleMusicAlbumData]? = nil) {
        self.status = status
        self.answer = answer
        self.hasSubscription = hasSubscription
        self.albums = albums
        self.artists = artists
        self.albumArtists = albumArtists
        self.searches = searches
        self.recentlyPlayed = recentlyPlayed
    }

    public func requestMusicAuthorization() async -> MusicAuthorizationResult {
        if status == .notDetermined { status = answer }
        return await MusicAuthorizationResult(status: status, hasSubscription: status == .authorized && hasSubscription)
    }

    public func isAuthorized() async -> Bool { status == .authorized }
    public func isAuthorizationDetermined() async -> Bool { status != .notDetermined }

    public func fetchAlbumData(by id: String) async throws -> AppleMusicAlbumData? {
        guard status == .authorized else { throw FakeMusicKitError.notAuthorized }
        guard let album = albums[id] else { throw missing("album \(id)") }
        return album
    }

    public func fetchArtistData(byId artistId: String) async throws -> AppleMusicArtistData? {
        guard let artist = artists[artistId] else { throw missing("artist \(artistId)") }
        return artist
    }

    public func fetchArtistData(forAlbumId albumId: String) async throws -> AppleMusicArtistData? {
        guard let id = albumArtists[albumId], let artist = artists[id] else { throw missing("artist of album \(albumId)") }
        return artist
    }
    public func searchAlbums(searchTerm: String) async throws -> [AppleMusicAlbumData] { throw missing("album search \(searchTerm)") }
    public func search(searchTerm: String) async throws -> MusicSearchResults {
        guard let results = searches[searchTerm] else { throw missing("search \(searchTerm)") }
        return results
    }
    public func fetchRecentlyPlayedAlbums() async throws -> [AppleMusicAlbumData] {
        guard let recentlyPlayed else { throw missing("recently played") }
        return recentlyPlayed
    }

    private func missing(_ request: String) -> FakeMusicKitError {
        NetworkGuard.record("missing music fixture: \(request)")
        return .noFixture
    }
}
