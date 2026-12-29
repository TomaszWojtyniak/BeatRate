//
//  MusicKitService.swift
//  MusicKitService
//
//  Created by Tomasz Wojtyniak on 30/06/2025.
//

#if !LOGIC_ONLY
import Analytics
import OSLog
import MusicKit
import Models
import MusicKitService

public actor MusicKitService: MusicKitServiceProtocol {

    /// Albums, artists and search. MusicKit's typed catalog requests are not used: they
    /// read the catalog of the user's own country, and the app shows everyone the US one.
    private let catalog: AppleMusicCatalog

    private var canPlayAppleMusic: Bool = false

    public init() {
        self.init(dataSource: MusicKitDataSource())
    }

    init(dataSource: any AppleMusicDataSource) {
        catalog = AppleMusicCatalog(dataSource: dataSource)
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
            return await MusicAuthorizationResult(status: MusicAccessStatus(status), hasSubscription: false)
        }

        if let subscription = await currentSubscription(timeout: Constants.subscriptionTimeout) {
            canPlayAppleMusic = subscription.canPlayCatalogContent
            CrashLogger.log("Subscription: canPlayCatalogContent \(subscription.canPlayCatalogContent), canBecomeSubscriber \(subscription.canBecomeSubscriber)")
        } else {
            CrashLogger.log("Subscription check timed out, keeping canPlay \(canPlayAppleMusic)")
        }
        CrashLogger.setValue("\(canPlayAppleMusic)", forKey: "apple_music_subscription")

        return await MusicAuthorizationResult(status: MusicAccessStatus(status), hasSubscription: canPlayAppleMusic)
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

    // MARK: - Catalog

    public func fetchAlbumData(by id: String) async throws -> AppleMusicAlbumData? {
        try await catalog.album(id: id)
    }

    public func fetchArtistData(byId artistId: String) async throws -> AppleMusicArtistData? {
        try await catalog.artist(id: artistId)
    }

    public func fetchArtistData(forAlbumId albumId: String) async throws -> AppleMusicArtistData? {
        try await catalog.artist(albumId: albumId)
    }

    public func searchAlbums(searchTerm: String) async throws -> [AppleMusicAlbumData] {
        try await catalog.searchAlbums(term: searchTerm)
    }

    public func search(searchTerm: String) async throws -> MusicSearchResults {
        try await catalog.search(term: searchTerm)
    }

    // MARK: - Recently Played

    /// Returns the user's recently-played albums, most recent first, as the US catalog has them.
    public func fetchRecentlyPlayedAlbums() async throws -> [AppleMusicAlbumData] {
        var request = MusicRecentlyPlayedContainerRequest()
        // Apple Music caps the recently-played limit at 10
        request.limit = Constants.albumRecentLimit
        let response = try await request.response()

        let played = response.items.compactMap { item -> String? in
            guard case let .album(album) = item else { return nil }
            return album.id.rawValue
        }
        let albums = try await catalog.albums(ids: played)
        // Playlists and stations are dropped, so "played only playlists" also ends up empty.
        CrashLogger.log("Recently played: \(response.items.count) items → \(played.count) albums, \(albums.count) in the US catalog")
        return albums
    }

    private enum Constants {
        static let albumRecentLimit: Int = 10
        static let subscriptionTimeout: Duration = .seconds(2)
    }
}
#endif
