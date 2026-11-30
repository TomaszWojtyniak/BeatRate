//
//  MusicKitService.swift
//  MusicKitService
//
//  Created by Tomasz Wojtyniak on 30/06/2025.
//

import Analytics
import OSLog
import MusicKit
import Models

public actor MusicKitService: MusicKitServiceProtocol {
    public static let shared = MusicKitService()

    let analyticsManager: AnalyticsManager
    private let dataSource: any AppleMusicDataSource

    private var canPlayAppleMusic: Bool = false
    /// The user's storefront country code, cached for the actor's lifetime.
    private var cachedStorefront: String?

    public init(analyticsManager: AnalyticsManager = .shared) {
        self.init(analyticsManager: analyticsManager, dataSource: MusicKitDataSource())
    }

    init(analyticsManager: AnalyticsManager, dataSource: any AppleMusicDataSource) {
        self.analyticsManager = analyticsManager
        self.dataSource = dataSource
    }

    // MARK: - Authorization

    public func isAuthorized() async -> Bool {
        MusicAuthorization.currentStatus == .authorized
    }

    public func isAuthorizationDetermined() async -> Bool {
        MusicAuthorization.currentStatus != .notDetermined
    }

    public func requestMusicAuthorization() async -> MusicAuthorizationResult {
        let status = await MusicAuthorization.request()
        CrashLogger.log("Authorization status: \(status)", to: .musicService, level: .info)
        CrashLogger.setValue("\(status)", forKey: "apple_music_auth")

        guard status == .authorized else {
            return await MusicAuthorizationResult(status: status, hasSubscription: false)
        }

        if let subscription = await currentSubscription(timeout: Constants.subscriptionTimeout) {
            canPlayAppleMusic = subscription.canPlayCatalogContent
            CrashLogger.log("Subscription: canPlayCatalogContent \(subscription.canPlayCatalogContent), canBecomeSubscriber \(subscription.canBecomeSubscriber)")
        } else {
            CrashLogger.log("Subscription check timed out, keeping canPlay \(canPlayAppleMusic)")
        }
        CrashLogger.setValue("\(canPlayAppleMusic)", forKey: "apple_music_subscription")

        return await MusicAuthorizationResult(status: status, hasSubscription: canPlayAppleMusic)
    }

    /// First value from `MusicSubscription.subscriptionUpdates`, or nil when none
    /// arrives within `timeout` — the stream never yields on accounts without an
    /// Apple Music capability, so the caller must not await it unbounded.
    private func currentSubscription(timeout: Duration) async -> MusicSubscription? {
        await Self.value(within: timeout) {
            for await subscription in MusicSubscription.subscriptionUpdates {
                return subscription
            }
            return nil
        }
    }

    /// What `operation` returns, or nil if `timeout` passes first. The operation
    /// reads the stream itself: MusicKit's update streams are not `Sendable`, so
    /// they must not cross into the task group.
    nonisolated static func value<T: Sendable>(within timeout: Duration, _ operation: @escaping @Sendable () async -> T?) async -> T? {
        await withTaskGroup(of: T?.self) { group in
            group.addTask {
                await operation()
            }

            group.addTask {
                try? await Task.sleep(for: timeout)
                return nil
            }

            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
    }

    // MARK: - Album Lookup

    public func fetchAlbumData(by id: String) async throws -> AppleMusicAlbumData? {
        // Tracks come from the raw API rather than the `.tracks` extended property:
        // MusicKit's decoder logs a spurious "[Model] No catalogID..." console
        // error for every track it decodes.
        async let tracks = fetchTracks(albumId: id)

        let request = MusicCatalogResourceRequest<Album>(matching: \.id, equalTo: MusicItemID(id))
        let response = try await request.response()

        guard let album = response.items.first else { return nil }
        
        let loadedTracks: [Models.Track]?
        do {
            loadedTracks = try await tracks
        } catch {
            CrashLogger.log("Failed to fetch tracks for album \(id): \(error)", to: .musicService)
            loadedTracks = nil
        }
        return albumData(from: album, tracks: loadedTracks)
    }

    /// Fetches an album's tracks through the raw `albums/{id}/tracks` relationship
    /// endpoint, following pagination until the full list is collected.
    func fetchTracks(albumId: String) async throws -> [Models.Track] {
        var tracks: [Models.Track] = []
        var nextURL: URL? = AppleMusicAPI.albumTracks(storefront: try await storefront(), albumId: albumId)

        while let url = nextURL {
            let data = try await dataSource.data(for: URLRequest(url: url))
            let page = try JSONDecoder().decode(AppleMusicTracksPage.self, from: data)
            tracks.append(contentsOf: page.tracks)
            nextURL = page.next.flatMap(AppleMusicAPI.nextPage)
        }

        return tracks
    }

    private func storefront() async throws -> String {
        if let cachedStorefront {
            return cachedStorefront
        }
        let storefront = try await dataSource.countryCode()
        cachedStorefront = storefront
        return storefront
    }

    // MARK: - Artist Lookup

    public func fetchArtistData(byId artistId: String) async throws -> AppleMusicArtistData? {
        let request = MusicCatalogResourceRequest<Artist>(matching: \.id, equalTo: MusicItemID(artistId))
        let response = try await request.response()

        guard let artist = response.items.first else { return nil }

        let detailedArtist = try await artist.with([.fullAlbums, .singles, .latestRelease])
        let fullAlbums = try await allBatches(of: detailedArtist.fullAlbums)
        let singles = try await allBatches(of: detailedArtist.singles)

        return artistData(
            from: detailedArtist,
            albums: fullAlbums.map { albumData(from: $0) },
            singles: singles.map { albumData(from: $0) },
            latestRelease: detailedArtist.latestRelease.map { albumData(from: $0) }
        )
    }

    public func fetchArtistData(forAlbumId albumId: String) async throws -> AppleMusicArtistData? {
        var request = MusicCatalogResourceRequest<Album>(matching: \.id, equalTo: MusicItemID(albumId))
        request.properties = [.artists]
        let response = try await request.response()

        guard let artist = response.items.first?.artists?.first else { return nil }

        return try await fetchArtistData(byId: artist.id.rawValue)
    }

    /// Collects an album relationship across its paginated batches, capped so
    /// huge discographies don't fan out into unbounded requests.
    private func allBatches(of collection: MusicItemCollection<Album>?) async throws -> [Album] {
        try await Self.allBatches(of: collection, maxBatches: Constants.maxArtistAlbumBatches)
    }

    nonisolated static func allBatches<Batch: PagedBatch>(of collection: Batch?, maxBatches: Int) async throws -> [Batch.Element] {
        guard let collection else { return [] }

        var items = Array(collection)
        var currentBatch = collection
        var batchCount = 1

        while currentBatch.hasNextBatch, batchCount < maxBatches {
            guard let nextBatch = try await currentBatch.nextPage() else { break }
            items.append(contentsOf: nextBatch)
            currentBatch = nextBatch
            batchCount += 1
        }

        return items
    }

    // MARK: - Catalog Search

    public func searchAlbums(searchTerm: String) async throws -> [AppleMusicAlbumData] {
        guard !searchTerm.isEmpty else { return [] }

        var request = MusicCatalogSearchRequest(term: searchTerm, types: [Album.self])
        request.limit = Constants.albumSearchLimit
        let response = try await request.response()

        return response.albums.map { albumData(from: $0) }
    }

    public func search(searchTerm: String) async throws -> MusicSearchResults {
        guard !searchTerm.isEmpty else { return .empty }

        var request = MusicCatalogSearchRequest(term: searchTerm, types: [Album.self, Artist.self])
        request.limit = Constants.albumSearchLimit
        let response = try await request.response()

        return MusicSearchResults(
            albums: response.albums.map { albumData(from: $0) },
            artists: response.artists.map { artistData(from: $0) }
        )
    }

    // MARK: - Recently Played

    /// Returns the user's recently-played albums, most recent first.
    public func fetchRecentlyPlayedAlbums() async throws -> [AppleMusicAlbumData] {
        var request = MusicRecentlyPlayedContainerRequest()
        // Apple Music caps the recently-played limit at 10
        request.limit = Constants.albumRecentLimit
        let response = try await request.response()

        let albums = response.items.compactMap { item -> AppleMusicAlbumData? in
            guard case let .album(album) = item else { return nil }
            return albumData(from: album)
        }
        // Playlists and stations are dropped, so "played only playlists" also ends up empty.
        CrashLogger.log("Recently played: \(response.items.count) items → \(albums.count) albums")
        return albums
    }

    // MARK: - Album Mapping

    /// Maps a MusicKit catalog album to the app-facing model.
    func albumData(from album: Album, tracks: [Models.Track]? = nil) -> AppleMusicAlbumData {
        AppleMusicAlbumData(
            id: album.id.rawValue,
            title: album.title,
            artist: album.artistName,
            coverUrl: album.artwork?.url(width: Constants.albumCoverSize, height: Constants.albumCoverSize),
            releaseDate: album.releaseDate,
            genre: album.genreNames.first,
            tracks: tracks,
            recordLabel: album.recordLabelName,
            copyright: album.copyright,
            appleMusicUrl: album.url
        )
    }

    // MARK: - Artist Mapping

    /// Maps a MusicKit catalog artist to the app-facing model.
    func artistData(from artist: Artist,
                            albums: [AppleMusicAlbumData]? = nil,
                            singles: [AppleMusicAlbumData]? = nil,
                            latestRelease: AppleMusicAlbumData? = nil) -> AppleMusicArtistData {
        AppleMusicArtistData(
            id: artist.id.rawValue,
            name: artist.name,
            imageUrl: artist.artwork?.url(width: Constants.albumCoverSize, height: Constants.albumCoverSize),
            genres: artist.genreNames ?? [],
            appleMusicUrl: artist.url,
            albums: albums,
            singles: singles,
            latestRelease: latestRelease
        )
    }

    private enum Constants {
        static let albumCoverSize: Int = 300
        static let albumSearchLimit: Int = 20
        static let albumRecentLimit: Int = 10
        // Relationship batches hold 25 items, so four batches ≈ 100 albums per section.
        static let maxArtistAlbumBatches: Int = 4
        static let subscriptionTimeout: Duration = .seconds(2)
    }
}

/// One page of a paginated MusicKit relationship, so batching can be tested
/// without the catalog.
nonisolated protocol PagedBatch: Sequence {
    var hasNextBatch: Bool { get }
    func nextPage() async throws -> Self?
}

// The Decodable constraint is load-bearing: without it `nextBatch()` binds to
// MusicKit's unconstrained overload, which traps on the first real next batch.
extension MusicItemCollection: PagedBatch where MusicItemType: Decodable {
    func nextPage() async throws -> Self? {
        try await nextBatch()
    }
}
