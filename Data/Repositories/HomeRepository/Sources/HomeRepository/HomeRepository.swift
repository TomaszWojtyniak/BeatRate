//
//  HomeRepository.swift
//  HomeRepository
//
//  Created by Tomasz Wojtyniak on 31/07/2025.
//

import Foundation
import OSLog
import Analytics
import CoreApp
import Models
import MusicRepository
import FirebaseService
import SwiftDataManager

private enum HomeRepositoryError: Error {
    case albumDataMismatch
}

public protocol HomeRepositoryProtocol: Sendable {
    func fetchHomeSections() async throws -> [HomeSection]
    func getUserRating(albumId: String) async throws -> Double?
    func saveAlbumRating(albumId: String, rating: Double, albumMetadata: (artist: String, title: String)?) async throws
    func getCachedAlbum(albumId: String) async throws -> AlbumModel?
    func fetchAndCacheAlbum(albumId: String) async throws -> AlbumModel
    func getFirebaseAlbumData(albumId: String) async throws -> FirebaseAlbumData?
    /// The albums the user has rated, as of the last `fetchHomeSections`, with no read of its
    /// own; a guest's are on the device. Nil while a signed-in user's are not known.
    func ratedAlbumIds() async -> Set<String>?
    func invalidateUserCache() async
}

public actor HomeRepository: HomeRepositoryProtocol {

    let databaseFirebaseService: DatabaseFirebaseServiceProtocol
    let musicRepository: MusicRepositoryProtocol
    let swiftDataManager: SwiftDataManager
    private let userDefaults: UserDefaultsManager

    private var homeSections: [HomeSection] = []
    /// From the last ratings read, with the user they belong to.
    private var lastRated: (userId: String, albumIds: Set<String>)?

    // Performance optimization: Cache user ID to avoid repeated MainActor hops
    private var cachedUserId: String?
    private var userIdCacheTime: Date?
    private let userIdCacheDuration: TimeInterval = 300 // 5 minutes
    private let now: @Sendable () -> Date

    public init(databaseFirebaseService: DatabaseFirebaseServiceProtocol,
                musicRepository: MusicRepositoryProtocol,
                swiftDataManager: SwiftDataManager,
                userDefaults: UserDefaultsManager,
                now: @escaping @Sendable () -> Date = Date.init) {
        self.databaseFirebaseService = databaseFirebaseService
        self.musicRepository = musicRepository
        self.swiftDataManager = swiftDataManager
        self.userDefaults = userDefaults
        self.now = now
    }
    
    public func fetchHomeSections() async throws -> [HomeSection] {
        let sections: [HomeSection]

        // Try to get from cache first if valid
        if let cachedSections = try await getCachedSectionsIfValid() {
            sections = cachedSections
        } else {
            // Fetch fresh data if cache miss or invalid
            let firebaseSections = try await databaseFirebaseService.fetchSections()
            let newHomeSections = try await buildHomeSections(from: firebaseSections)

            // Update cache with new sections
            try await swiftDataManager.cacheSections(newHomeSections)
            sections = newHomeSections
        }

        // Overlay the signed-in user's own ratings so every rated album shows its chip
        let enrichedSections = await applyUserRatings(to: sections)
        self.homeSections = enrichedSections
        return enrichedSections
    }
    
    public func getUserRating(albumId: String) async throws -> Double? {
        // Use cached user ID to avoid MainActor hop
        guard let currentUserId = try await getCurrentUserId(), !currentUserId.isEmpty else {
            return guestRatings[albumId]
        }

        // Check cache first (7-day validity)
        if let cachedRating = try await swiftDataManager.getCachedUserRating(albumId: albumId) {
            Logger.homeRepository.info("Returning cached user rating for album: \(albumId)")
            return cachedRating
        }

        // Fetch from Firebase and cache
        return try await readAndCacheUserRating(albumId: albumId, userId: currentUserId)
    }

    public func saveAlbumRating(albumId: String, rating: Double, albumMetadata: (artist: String, title: String)? = nil) async throws {
        // Use cached user ID to avoid MainActor hop
        guard let currentUserId = try await getCurrentUserId(), !currentUserId.isEmpty else {
            CrashLogger.log("Cannot save rating: User not logged in", to: .homeRepository)
            throw HomeRepositoryError.albumDataMismatch
        }

        // A rating of 0 means "remove my rating", not "store a zero" — otherwise
        // the 0 drags the album average down and counts as a vote.
        if rating <= 0 {
            try await removeAndUncacheUserRating(albumId: albumId, userId: currentUserId)
        } else {
            try await writeAndCacheUserRating(albumId: albumId, userId: currentUserId, rating: rating, albumMetadata: albumMetadata)
        }
    }

    public func getCachedAlbum(albumId: String) async throws -> AlbumModel? {
        return try await swiftDataManager.getCachedAlbum(id: albumId)
    }

    public func getFirebaseAlbumData(albumId: String) async throws -> FirebaseAlbumData? {
        return try await databaseFirebaseService.fetchAlbumData(albumId: albumId)
    }

    public func ratedAlbumIds() async -> Set<String>? {
        guard let userId = (try? await getCurrentUserId()) ?? nil, !userId.isEmpty else {
            return Set(guestRatings.keys)
        }
        guard let lastRated, lastRated.userId == userId else { return nil }
        return lastRated.albumIds
    }

    /// Invalidate cached user ID (call on logout)
    public func invalidateUserCache() async {
        lastRated = nil
        cachedUserId = nil
        userIdCacheTime = nil
    }

    // MARK: - Private Helper Methods

    /// What a guest rated in the onboarding, still waiting on the device for an account.
    private var guestRatings: [String: Double] {
        Dictionary(userDefaults.guestRatings.map { ($0.album.id, $0.rating) }, uniquingKeysWith: { first, _ in first })
    }

    /// Get current user ID with caching to reduce MainActor hops
    /// Performance: Caches user ID for 5 minutes to avoid repeated SwiftDataManager calls
    private func getCurrentUserId() async throws -> String? {
        // Check cache first
        if let cached = cachedUserId,
           let cacheTime = userIdCacheTime,
           now().timeIntervalSince(cacheTime) < userIdCacheDuration {
            return cached
        }

        // Fetch and cache
        let userId = try await swiftDataManager.getCurrentUserId()
        cachedUserId = userId
        userIdCacheTime = now()
        return userId
    }

    /// Returns cached sections if cache is valid, nil otherwise
    private func getCachedSectionsIfValid() async throws -> [HomeSection]? {
        guard await swiftDataManager.isCacheValid() else {
            return nil
        }

        do {
            let cachedSections = try await swiftDataManager.getCachedSections()
            // Sections without a single album were built while MusicKit was
            // refused — every lookup failed and was dropped. Serving them would
            // keep Home blank for the rest of the 24h window after access is granted.
            if cachedSections.contains(where: { !$0.albums.isEmpty }) {
                Logger.homeRepository.info("Returning cached sections")
                return cachedSections
            }
        } catch {
            CrashLogger.log("Failed to get cached sections: \(error)", to: .homeRepository)
        }

        return nil
    }

    private func applyUserRatings(to sections: [HomeSection]) async -> [HomeSection] {
        guard let userId = (try? await getCurrentUserId()) ?? nil, !userId.isEmpty else {
            return applying(guestRatings, to: sections)
        }

        // One read for the whole map; on failure (e.g. offline) keep cache values.
        guard let ratings = try? await databaseFirebaseService.getAllUserRatings(userId: userId) else {
            return sections
        }
        lastRated = (userId, Set(ratings.keys))

        // Persist so subsequent and offline loads agree with Firebase.
        try? await swiftDataManager.cacheUserRatings(ratings)

        return applying(ratings, to: sections)
    }

    /// Rebuilds `sections` with each album's `userRating` taken from `ratings`.
    /// The map is authoritative: albums missing from it come back unrated.
    private func applying(_ ratings: [String: Double], to sections: [HomeSection]) -> [HomeSection] {
        sections.map { section in
            HomeSection(
                name: section.name,
                analyticsName: section.analyticsName,
                namePL: section.namePL,
                albums: section.albums.map { album in
                    AlbumModel(
                        id: album.id,
                        appleMusicAlbumData: album.appleMusicAlbumData,
                        firebaseAlbumData: album.firebaseAlbumData,
                        userRating: ratings[album.id]
                    )
                }
            )
        }
    }

    /// Builds home sections from Firebase section data
    private func buildHomeSections(from firebaseSections: [FirebaseAlbumSection]) async throws -> [HomeSection] {
        // Use task group to fetch all sections in parallel
        return try await withThrowingTaskGroup(of: (order: Int, section: HomeSection).self) { group in
            for (index, section) in firebaseSections.enumerated() {
                group.addTask {
                    try Task.checkCancellation()
                    let albumModels = try await self.fetchAlbumsForSection(albumIds: section.albums)
                    let homeSection = HomeSection(name: section.name, namePL: section.namePL, albums: albumModels)
                    return (order: index, section: homeSection)
                }
            }

            // Collect results and sort by original order
            var results: [(order: Int, section: HomeSection)] = []
            for try await result in group {
                results.append(result)
            }

            return results.sorted { $0.order < $1.order }.map { $0.section }
        }
    }

    /// Fetches albums for a section, trying cache first then fetching from remote
    private func fetchAlbumsForSection(albumIds: [String]) async throws -> [AlbumModel] {
        // Remove duplicate album IDs while preserving first occurrence order
        var seenIds = Set<String>()
        let uniqueAlbumIds = albumIds.filter { albumId in
            if seenIds.contains(albumId) {
                Logger.homeRepository.warning("Skipping duplicate album ID: \(albumId)")
                return false
            }
            seenIds.insert(albumId)
            return true
        }

        // Fetch in parallel with a cap; order is preserved and failures drop out
        return await uniqueAlbumIds.concurrentCompactMap(maxConcurrent: Self.maxConcurrentAlbumFetches) { albumId in
            do {
                try Task.checkCancellation()
                // Try cache first, then fetch and cache
                if let cachedAlbum = try await self.swiftDataManager.getCachedAlbum(id: albumId) {
                    return cachedAlbum
                } else {
                    return try await self.fetchAndCacheAlbum(albumId: albumId)
                }
            } catch {
                Logger.homeRepository.error("Album not found for id: \(albumId) — \(error)")
                return nil
            }
        }
    }

    /// Caps parallel cache-miss fetches (MusicKit + Firebase per album) when
    /// hydrating a section's album list.
    /// As many as one catalog request takes: albums asked for together share it.
    private nonisolated static let maxConcurrentAlbumFetches = 25

    /// Fetches album from MusicKit and Firebase, validates, and caches it.
    ///
    /// The Firebase entry is optional by design. `albums/<id>` is world-readable
    /// but writable only with `auth != null`, so seeding it from this read path
    /// made every not-yet-seeded album throw for guests — and `fetchAlbumsForSection`
    /// drops throwing albums, so they silently vanished from a guest's feed.
    /// An album nobody has rated genuinely has no entry, and `saveUserRating`'s
    /// `ensureAlbumExists` creates it the moment a signed-in user rates it.
    public func fetchAndCacheAlbum(albumId: String) async throws -> AlbumModel {
        // Fetch from MusicKit and Firebase in parallel
        async let appleMusicAlbumTask = self.musicRepository.getAlbumDataById(albumId)
        async let firebaseAlbumDataTask = self.readAndCacheAlbumData(albumId: albumId)

        let musicData = try await appleMusicAlbumTask
        // Double optional: the read itself may fail, and the album may not be there.
        let firebaseData = (try? await firebaseAlbumDataTask) ?? nil

        // Build album model
        let album = AlbumModel(
            id: albumId,
            appleMusicAlbumData: musicData,
            firebaseAlbumData: firebaseData
        )

        // Validate album data matches (no await needed - synchronous validation)
        try validateAlbumData(album)

        // Cache the fetched album
        try await swiftDataManager.cacheAlbum(id: albumId, album: album)

        return album
    }

    /// Validates that Firebase and MusicKit data match for an album
    /// Performance: Made nonisolated and synchronous - no suspension point needed for simple validation
    private nonisolated func validateAlbumData(_ album: AlbumModel) throws {
        // No Firebase entry means there is nothing to contradict. An unrated
        // album is a valid state, not a mismatch.
        guard let firebaseData = album.firebaseAlbumData else { return }

        let firebaseTitle = firebaseData.title
        let firebaseArtist = firebaseData.artist
        let musicTitle = album.appleMusicAlbumData.title
        let musicArtist = album.appleMusicAlbumData.artist

        if firebaseTitle != musicTitle || firebaseArtist != musicArtist {
            let albumId = album.id
            CrashLogger.log("Wrong album data for album id: \(albumId)", to: .homeRepository)
            throw HomeRepositoryError.albumDataMismatch
        }
    }

    // MARK: - Private Cache Wrapper Methods

    /// Reads album data from Firebase and caches it
    private func readAndCacheAlbumData(albumId: String) async throws -> FirebaseAlbumData? {
        let data = try await databaseFirebaseService.fetchAlbumData(albumId: albumId)
        // Data is cached when full album is cached via cacheAlbum()
        return data
    }

    /// Reads user rating from Firebase and caches it
    private func readAndCacheUserRating(albumId: String, userId: String) async throws -> Double? {
        let rating = try await databaseFirebaseService.getUserRating(userId: userId, albumId: albumId)
        if let rating = rating {
            try await swiftDataManager.cacheUserRating(albumId: albumId, rating: rating)
            Logger.homeRepository.info("Read and cached user rating for album: \(albumId)")
        }
        return rating
    }

    /// Writes user rating to Firebase and updates cache (including recalculated album avgRating)
    private func writeAndCacheUserRating(albumId: String, userId: String, rating: Double, albumMetadata: (artist: String, title: String)?) async throws {
        // Save rating and get calculated avgRating/ratingCount back
        let (avgRating, ratingCount) = try await databaseFirebaseService.saveUserRating(
            userId: userId,
            albumId: albumId,
            rating: rating,
            albumMetadata: albumMetadata
        )

        // Cache the user rating
        try await swiftDataManager.cacheUserRating(albumId: albumId, rating: rating)

        // Update cache with new avgRating and ratingCount (no extra fetch needed)
        if let cachedAlbum = try await swiftDataManager.getCachedAlbum(id: albumId)?.firebaseAlbumData {
            let updatedFirebaseData = FirebaseAlbumData(
                artist: cachedAlbum.artist,
                avgRating: avgRating,
                createdAt: cachedAlbum.createdAt,
                ratingCount: ratingCount,
                title: cachedAlbum.title
            )
            try await swiftDataManager.updateCachedAlbum(albumId: albumId, firebaseData: updatedFirebaseData)
        }

        Logger.homeRepository.info("Wrote and cached user rating for album: \(albumId), new avg: \(avgRating)")
    }

    /// Removes the user's rating in Firebase and clears it from the cache, then
    /// refreshes the cached album with the recomputed avg/count. Mirrors
    /// `writeAndCacheUserRating` for the removal path.
    private func removeAndUncacheUserRating(albumId: String, userId: String) async throws {
        let (avgRating, ratingCount) = try await databaseFirebaseService.removeUserRating(userId: userId, albumId: albumId)

        try await swiftDataManager.removeCachedUserRating(albumId: albumId)

        if let cachedAlbum = try await swiftDataManager.getCachedAlbum(id: albumId)?.firebaseAlbumData {
            let updatedFirebaseData = FirebaseAlbumData(
                artist: cachedAlbum.artist,
                avgRating: avgRating,
                createdAt: cachedAlbum.createdAt,
                ratingCount: ratingCount,
                title: cachedAlbum.title
            )
            try await swiftDataManager.updateCachedAlbum(albumId: albumId, firebaseData: updatedFirebaseData)
        }

        Logger.homeRepository.info("Removed and uncached user rating for album: \(albumId), new avg: \(avgRating)")
    }
}
