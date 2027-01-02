//
//  AccountRepository.swift
//  AccountRepository
//
//  Created by Tomasz Wojtyniak on 15/01/2026.
//

import Foundation
import OSLog
import Analytics
import CoreApp
import Models
import HomeRepository
import MusicRepository
import FirebaseService
import SwiftDataManager

public protocol AccountRepositoryProtocol: Sendable {
    func getUserRatedAlbums() async throws -> [AlbumModel]
    func getRecentlyListenedAlbums(for player: MusicPlayer) async throws -> [AlbumModel]
    func getAlbumSections(recentlyListenedFor player: MusicPlayer?) async throws -> (rated: [AlbumModel]?, recentlyListened: [AlbumModel]?)
    /// What the user listened to lately and has not rated, at most `limit` albums. The listening
    /// history is kept for a day, like Home's sections, unless `refresh` asks for it anew; an
    /// album rated meanwhile is gone at once. Nil when it could not be loaded, so the caller can
    /// keep what it already shows.
    func getUnratedAlbums(for player: MusicPlayer?, limit: Int, refresh: Bool) async -> [AlbumModel]?
    func getFavoriteAlbums() async throws -> [AlbumModel]
    func setFavoriteAlbums(albumIds: [String]) async throws
}

public actor AccountRepository: AccountRepositoryProtocol {

    private let homeRepository: HomeRepositoryProtocol
    private let musicRepository: MusicRepositoryProtocol
    private let databaseFirebaseService: DatabaseFirebaseServiceProtocol
    private let swiftDataManager: SwiftDataManagerProtocol
    private let now: @Sendable () -> Date

    /// The listening history Home shows, and whose it is.
    // ponytail: in memory, so each launch loads it once; store it if that one request matters.
    private var history: (player: MusicPlayer, userId: String?, loadedAt: Date, albums: [AlbumModel])?
    private nonisolated static let historyValidity: TimeInterval = 86400

    public init(homeRepository: HomeRepositoryProtocol,
                musicRepository: MusicRepositoryProtocol,
                databaseFirebaseService: DatabaseFirebaseServiceProtocol,
                swiftDataManager: SwiftDataManagerProtocol,
                now: @escaping @Sendable () -> Date = Date.init) {
        self.homeRepository = homeRepository
        self.musicRepository = musicRepository
        self.databaseFirebaseService = databaseFirebaseService
        self.swiftDataManager = swiftDataManager
        self.now = now
    }

    public func getUserRatedAlbums() async throws -> [AlbumModel] {
        // Use cached user ID to avoid MainActor hop
        guard let currentUserId = try await getCurrentUserId(), !currentUserId.isEmpty else {
            Logger.accountRepository.info("Cannot get rated albums: User not logged in")
            return []
        }

        // Newest first, and the same read carries each album's rating
        let entries = try await databaseFirebaseService.getUserRatingsSorted(userId: currentUserId)
        return await ratedAlbums(entries)
    }

    public func getRecentlyListenedAlbums(for player: MusicPlayer) async throws -> [AlbumModel] {
        let ratings = await userRatings() ?? [:]
        return try await recentlyListened(for: player, ratings: ratings)
    }

    /// Loads the Account album sections (rated + recently listened) from a **single**
    /// `user_ratings` read: the rated section takes its newest-first ordering from
    /// it, and the recently-listened section takes its rating badges from it —
    /// instead of each section reading the node independently. Each section is
    /// `nil` when its fetch failed (as opposed to empty), so the caller can keep
    /// what it already shows.
    public func getAlbumSections(recentlyListenedFor player: MusicPlayer?) async throws -> (rated: [AlbumModel]?, recentlyListened: [AlbumModel]?) {
        guard let userId = try await getCurrentUserId(), !userId.isEmpty else {
            // Not logged in: no rated albums; recently listened is MusicKit-only.
            return (rated: [], recentlyListened: try? await recentlyListened(for: player, ratings: [:]))
        }

        let entries = try? await databaseFirebaseService.getUserRatingsSorted(userId: userId)
        let ratingsMap = Dictionary((entries ?? []).map { ($0.albumId, $0.rating) }, uniquingKeysWith: { first, _ in first })

        async let recentTask = recentlyListened(for: player, ratings: ratingsMap)
        var rated: [AlbumModel]?
        if let entries { rated = await ratedAlbums(entries) }
        return (rated: rated, recentlyListened: try? await recentTask)
    }

    public func getUnratedAlbums(for player: MusicPlayer?, limit: Int, refresh: Bool) async -> [AlbumModel]? {
        // Without the ratings every album would look unrated.
        guard let history = try? await loadHistory(for: player, refresh: refresh),
              let ratedIds = await homeRepository.ratedAlbumIds() else { return nil }
        return Array(history.filter { !ratedIds.contains($0.id) }.prefix(limit))
    }

    private func loadHistory(for player: MusicPlayer?, refresh: Bool) async throws -> [AlbumModel] {
        guard let player else { return [] }
        let userId = try await getCurrentUserId()
        if !refresh, let history, history.player == player, history.userId == userId,
           now().timeIntervalSince(history.loadedAt) < Self.historyValidity {
            return history.albums
        }
        let albums = try await recentlyListened(for: player, ratings: [:])
        history = (player, userId, now(), albums)
        return albums
    }

    /// Albums for `entries`, in order, each carrying the user's own rating — the
    /// cached copy can lack it for an album fetched just now, and the Account
    /// average is computed from these.
    private func ratedAlbums(_ entries: [(albumId: String, rating: Double)]) async -> [AlbumModel] {
        let ratings = Dictionary(entries.map { ($0.albumId, $0.rating) }, uniquingKeysWith: { first, _ in first })
        return await albums(forIds: entries.map(\.albumId)).map {
            AlbumModel(id: $0.id, appleMusicAlbumData: $0.appleMusicAlbumData, firebaseAlbumData: $0.firebaseAlbumData, userRating: ratings[$0.id])
        }
    }

    /// Fetches recently-listened albums and badges each with the caller-supplied
    /// ratings. Rethrows so the caller can tell "this failed" from "this is
    /// empty" — collapsing the two made rate-limited fetches look like an empty
    /// listening history. A `nil` player (none selected) is genuinely empty.
    private func recentlyListened(for player: MusicPlayer?, ratings: [String: Double]) async throws -> [AlbumModel] {
        guard let player else { return [] }
        let musicData = try await musicRepository.fetchRecentlyListenedAlbums(for: player)
        var seenIds = Set<String>()
        let albums = musicData.compactMap { data -> AlbumModel? in
            guard seenIds.insert(data.id).inserted else { return nil }
            return AlbumModel(id: data.id, appleMusicAlbumData: data, firebaseAlbumData: nil, userRating: ratings[data.id])
        }
        Logger.accountRepository.info("Loaded \(albums.count) recently listened albums for \(player.rawValue)")
        return albums
    }

    /// The user's `albumId -> rating` map, for badging albums that arrive from a
    /// rating-less source. One Firebase read; `nil` on failure (e.g. offline) so
    /// callers gracefully fall back to unrated.
    private func userRatings() async -> [String: Double]? {
        guard let userId = (try? await getCurrentUserId()) ?? nil, !userId.isEmpty else {
            return nil
        }
        return try? await databaseFirebaseService.getAllUserRatings(userId: userId)
    }

    public func getFavoriteAlbums() async throws -> [AlbumModel] {
        guard let currentUserId = try await getCurrentUserId(), !currentUserId.isEmpty else {
            Logger.accountRepository.info("Cannot get favorites: User not logged in")
            return []
        }

        let albumIds = try await databaseFirebaseService.getFavoriteAlbumIds(userId: currentUserId)
        return await hydratedFavorites(forIds: albumIds)
    }

    public func setFavoriteAlbums(albumIds: [String]) async throws {
        guard let currentUserId = try await getCurrentUserId(), !currentUserId.isEmpty else {
            Logger.accountRepository.info("Cannot save favorites: User not logged in")
            return
        }

        try await databaseFirebaseService.saveFavoriteAlbumIds(userId: currentUserId, albumIds: albumIds)
    }

    // MARK: - Private Helpers

    /// Caps parallel cache-miss fetches (MusicKit + Firebase per album) when
    /// hydrating long rated-album lists.
    /// As many as one catalog request takes: albums asked for together share it.
    private nonisolated static let maxConcurrentAlbumFetches = 25

    /// Hydrates a list of album IDs into full `AlbumModel`s
    private func albums(forIds albumIds: [String]) async -> [AlbumModel] {
        await albumIds.concurrentCompactMap(maxConcurrent: Self.maxConcurrentAlbumFetches) { albumId in
            do {
                // Try cache first, then fetch and cache
                if let cachedAlbum = try await self.homeRepository.getCachedAlbum(albumId: albumId) {
                    return cachedAlbum
                } else {
                    return try await self.homeRepository.fetchAndCacheAlbum(albumId: albumId)
                }
            } catch {
                Logger.accountRepository.error("Failed to fetch album: \(albumId) — \(error)")
                return nil
            }
        }
    }

    /// Like `albums(forIds:)` but **lossless**: an ID that can't be fetched
    /// (offline + cache miss) yields a minimal placeholder instead of being
    /// dropped. Favorites are re-saved from this list, so dropping an ID here
    /// would silently and permanently delete a favorite that was merely
    /// transiently unavailable. The placeholder carries the real ID, so it
    /// survives the round-trip and AlbumDetails backfills it by ID on tap.
    private func hydratedFavorites(forIds albumIds: [String]) async -> [AlbumModel] {
        await albumIds.concurrentCompactMap(maxConcurrent: Self.maxConcurrentAlbumFetches) { albumId in
            do {
                if let cachedAlbum = try await self.homeRepository.getCachedAlbum(albumId: albumId) {
                    return cachedAlbum
                } else {
                    return try await self.homeRepository.fetchAndCacheAlbum(albumId: albumId)
                }
            } catch {
                Logger.accountRepository.error("Favorite \(albumId) unavailable; keeping placeholder — \(error)")
                return AlbumModel(
                    id: albumId,
                    appleMusicAlbumData: AppleMusicAlbumData(
                        id: albumId, title: "", artist: "", coverUrl: nil, releaseDate: nil, genre: nil
                    ),
                    firebaseAlbumData: nil
                )
            }
        }
    }

    private func getCurrentUserId() async throws -> String? {
        try await swiftDataManager.getCurrentUserId()
    }
}
