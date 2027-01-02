//
//  SwiftDataManager.swift
//  SwiftDataManager
//
//  Created by Tomasz Wojtyniak on 11/09/2025.
//

import SwiftData
import Foundation
import Models
import CoreApp
import Analytics
import OSLog

public protocol SwiftDataManagerProtocol: Sendable {
    var context: ModelContext { get }
    func cacheAlbum(id: String, album: AlbumModel) async throws
    func cacheSections(_ sections: [HomeSection]) async throws
    func getCachedSections() async throws -> [HomeSection]
    func getCachedAlbum(id: String) async throws -> AlbumModel?
    func updateCachedAlbum(albumId: String, firebaseData: FirebaseAlbumData) async throws
    func getCachedUserRating(albumId: String) async throws -> Double?
    func cacheUserRating(albumId: String, rating: Double) async throws
    func removeCachedUserRating(albumId: String) async throws
    func cacheUserRatings(_ ratings: [String: Double]) async throws
    func clearCache() async throws
    func clearAllCacheForLogout() async throws
    func isCacheValid() async -> Bool

    // User management methods
    func getCurrentUser() async throws -> User?
    func getCurrentUserId() async throws -> String?
    func setUserLoggedIn(userId: String) async throws
    func setUserLoggedOut() async throws
    func isUserLoggedIn() async -> Bool
    func observeLoginState() -> AsyncStream<Bool>

    // Recent albums methods
    func getRecentAlbums() async throws -> [AppleMusicAlbumData]
    func saveRecentAlbum(_ album: AppleMusicAlbumData) async throws
    func clearRecentAlbums() async throws

    // Listening history methods
    /// The history cached for `player` and `userId` less than a day ago, else nil.
    func getCachedHistory(player: MusicPlayer, userId: String?) async throws -> [AppleMusicAlbumData]?
    func cacheHistory(_ albums: [AppleMusicAlbumData], player: MusicPlayer, userId: String?) async throws
}

/// The one Keychain call logout needs, so tests don't touch the real Keychain.
nonisolated public protocol AppleUserIDStore: Sendable {
    func deleteAppleUserID() async throws
}

extension KeychainManager: AppleUserIDStore {}

private nonisolated struct NoAppleUserIDStore: AppleUserIDStore {
    func deleteAppleUserID() async throws {}
}

@Observable
@MainActor
public final class SwiftDataManager: SwiftDataManagerProtocol {
    public let container: ModelContainer
    private let appleUserIDStore: any AppleUserIDStore
    private let now: @Sendable () -> Date

    private let loginStateStream: AsyncStream<Bool>
    private let loginStateContinuation: AsyncStream<Bool>.Continuation

    public init(
        container: ModelContainer,
        appleUserIDStore: any AppleUserIDStore,
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        self.container = container
        self.appleUserIDStore = appleUserIDStore
        self.now = now

        // Create AsyncStream for login state changes
        var continuation: AsyncStream<Bool>.Continuation!
        self.loginStateStream = AsyncStream { cont in
            continuation = cont
        }
        self.loginStateContinuation = continuation
    }

    /// A manager over a throwaway in-memory store that never touches the
    /// Keychain — for previews and for other modules' tests.
    public static func inMemory(now: @escaping @Sendable () -> Date = Date.init) -> SwiftDataManager {
        SwiftDataManager(container: inMemoryContainer(), appleUserIDStore: NoAppleUserIDStore(), now: now)
    }

    /// A throwaway in-memory store with the app's schema, for hosts that build their own manager.
    public static func inMemoryContainer() -> ModelContainer {
        try! ModelContainer(for: schema, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }

    static let schema = Schema([CachedAlbum.self, CachedSection.self, User.self, RecentAlbum.self, CachedHistory.self])

    /// A store that will not open — corrupted, or written by a schema this build
    /// no longer understands — is discarded and rebuilt rather than crashing on
    /// launch. Without this, the first release that changes a `@Model` bricks the
    /// app for every existing user, and there is no way to ship a fix they can
    /// reach.
    ///
    /// Everything here is rebuildable, but not all of it is *derived*: the `User`
    /// row carries the login flag and Firebase uid. Wiping it would read as a
    /// sign-out, so `GetSplashUseCase.isUserLoggedIn()` rebuilds that row from the
    /// Keychain Apple ID plus Firebase's own session, both of which outlive this
    /// store. Any future model holding state that is not recoverable from
    /// elsewhere must not live in this container.
    public static func makeContainer(
        open: (Schema) throws -> ModelContainer = { try ModelContainer(for: $0) },
        destroyStore: () -> Void = destroyStore
    ) -> ModelContainer {
        do {
            return try open(schema)
        } catch {
            CrashLogger.log("Cache store unusable (\(error)) — rebuilding it from scratch", to: .swiftDataManager)
        }

        destroyStore()

        do {
            return try open(schema)
        } catch {
            // Nothing left to fall back to but memory. The app launches and works;
            // the cache simply does not survive relaunch.
            CrashLogger.log("Rebuild failed (\(error)) — running with an in-memory cache", to: .swiftDataManager, level: .fault)
            // A memory-only container with a valid schema has no failure mode left.
            return try! ModelContainer(for: schema, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        }
    }

    /// Removes the default store and its write-ahead log siblings.
    @usableFromInline nonisolated static func destroyStore() {
        let store = URL.applicationSupportDirectory.appending(path: "default.store")
        for path in [store.path, store.path + "-shm", store.path + "-wal"] {
            try? FileManager.default.removeItem(atPath: path)
        }
    }

    public func observeLoginState() -> AsyncStream<Bool> {
        return loginStateStream
    }
    
    public var context: ModelContext {
        get {
            container.mainContext
        }
    }

    public func clearAllCacheForLogout() async throws {
        try context.delete(model: CachedAlbum.self)
        try context.delete(model: CachedSection.self)
        try context.delete(model: RecentAlbum.self)
        try context.delete(model: CachedHistory.self)
        try context.save()
    }
    
    // MARK: - Home sections
    
    public func cacheSections(_ sections: [HomeSection]) async throws {
        // Clear existing sections
        try context.delete(model: CachedSection.self)
        
        for (index, section) in sections.enumerated() {
            // Extract album IDs to preserve order
            let orderedAlbumIds = section.albums.map { $0.id }

            let cachedSection = CachedSection(
                sectionId: "section_\(index)",
                name: section.name,
                namePL: section.namePL,
                order: index,
                orderedAlbumIds: orderedAlbumIds
            )

            var cachedAlbums: [CachedAlbum] = []
            for album in section.albums {
                // Use actual album ID (Apple Music catalog ID)
                let albumId = album.id

                // Check if album already exists
                let descriptor = FetchDescriptor<CachedAlbum>(
                    predicate: #Predicate { $0.id == albumId }
                )

                let existingAlbum = try context.fetch(descriptor).first

                guard let cachedAlbum = existingAlbum ?? CachedAlbum(
                    id: albumId,
                    appleMusicAlbumData: album.appleMusicAlbumData,
                    firebaseAlbumData: album.firebaseAlbumData
                ) else { continue }

                if existingAlbum == nil {
                    context.insert(cachedAlbum)
                }
                cachedAlbums.append(cachedAlbum)
            }
            
            cachedSection.albums = cachedAlbums
            context.insert(cachedSection)
        }
        
        try context.save()
    }
    
    public func getCachedSections() async throws -> [HomeSection] {
        let descriptor = FetchDescriptor<CachedSection>(
            sortBy: [SortDescriptor(\.order)]
        )
        let sections = try context.fetch(descriptor)
        return sections.map { $0.toHomeSection() }
    }
    
    public func clearCache() async throws {
        try context.delete(model: CachedAlbum.self)
        try context.delete(model: CachedSection.self)
        try context.save()
    }
    
    public func isCacheValid() async -> Bool {
        let descriptor = FetchDescriptor<CachedSection>()
        let sections = try? context.fetch(descriptor)
        
        guard let sections, !sections.isEmpty else { return false }
        
        // Check if cache is less than 24 hours old
        let dayAgo = now().addingTimeInterval(-86400)
        return sections.allSatisfy { $0.lastUpdated > dayAgo }
    }
    
    // MARK: - Album
    
    public func cacheAlbum(id: String, album: AlbumModel) async throws {
        guard let cachedAlbum = CachedAlbum(
            id: id,
            appleMusicAlbumData: album.appleMusicAlbumData,
            firebaseAlbumData: album.firebaseAlbumData
        ) else { return }
        context.insert(cachedAlbum)
        try context.save()
    }
    
    public func getCachedAlbum(id: String) async throws -> AlbumModel? {
        let descriptor = FetchDescriptor<CachedAlbum>(
            predicate: #Predicate { $0.id == id }
        )
        return try context.fetch(descriptor).first.flatMap { $0.toAlbumModel() }
    }

    public func updateCachedAlbum(albumId: String, firebaseData: FirebaseAlbumData) async throws {
        let descriptor = FetchDescriptor<CachedAlbum>(
            predicate: #Predicate { $0.id == albumId }
        )

        guard let cachedAlbum = try context.fetch(descriptor).first else {
            return // Album not in cache, nothing to update
        }

        cachedAlbum.firebaseAlbumData = firebaseData
        // Keep lastUpdated unchanged so cache remains valid
        try context.save()
    }
    
    // MARK: - User rating

    public func getCachedUserRating(albumId: String) async throws -> Double? {
        let descriptor = FetchDescriptor<CachedAlbum>(
            predicate: #Predicate { $0.id == albumId }
        )

        guard let cachedAlbum = try context.fetch(descriptor).first else {
            return nil
        }

        // Check if user rating cache is valid (7 days)
        if let updatedAt = cachedAlbum.userRatingUpdatedAt {
            let sevenDaysAgo = now().addingTimeInterval(-(7 * 24 * 60 * 60)) // 7 days in seconds
            if updatedAt > sevenDaysAgo {
                return cachedAlbum.userRating
            }
        }

        return nil
    }

    public func cacheUserRating(albumId: String, rating: Double) async throws {
        let descriptor = FetchDescriptor<CachedAlbum>(
            predicate: #Predicate { $0.id == albumId }
        )

        guard let cachedAlbum = try context.fetch(descriptor).first else {
            return // Album not in cache, nothing to update
        }

        cachedAlbum.userRating = rating
        cachedAlbum.userRatingUpdatedAt = now()
        try context.save()
    }

    /// Clears the cached user rating so a removed rating isn't served for the
    /// 7-day cache window. Nils both fields → `getCachedUserRating` misses.
    public func removeCachedUserRating(albumId: String) async throws {
        let descriptor = FetchDescriptor<CachedAlbum>(
            predicate: #Predicate { $0.id == albumId }
        )

        guard let cachedAlbum = try context.fetch(descriptor).first else {
            return
        }

        cachedAlbum.userRating = nil
        cachedAlbum.userRatingUpdatedAt = nil
        try context.save()
    }

    /// Bulk-syncs the user rating on every cached album against `ratings`, the
    /// complete server-side map. Authoritative in both directions — an album
    /// missing from the map is cleared, matching `HomeRepository.applying(_:to:)`;
    /// leaving it set is how a rating removed on another device used to linger
    /// here for the rest of the cache window.
    ///
    /// The cache is small (home + viewed albums), so fetching all and filtering
    /// in memory avoids a large `IN`-style predicate.
    public func cacheUserRatings(_ ratings: [String: Double]) async throws {
        let syncedAt = now()
        var didUpdate = false
        for cachedAlbum in try context.fetch(FetchDescriptor<CachedAlbum>()) {
            let rating = ratings[cachedAlbum.id]
            guard cachedAlbum.userRating != rating else { continue }
            cachedAlbum.userRating = rating
            cachedAlbum.userRatingUpdatedAt = rating == nil ? nil : syncedAt
            didUpdate = true
        }

        if didUpdate {
            try context.save()
        }
    }
    
    // MARK: - User Management
    
    public func getCurrentUser() async throws -> User? {
        let descriptor = FetchDescriptor<User>()
        let users = try context.fetch(descriptor)

        // Safety check: If multiple Users exist (shouldn't happen), clean up duplicates
        if users.count > 1 {
            Logger.swiftDataManager.debug("⚠️ SwiftDataManager: Found \(users.count) User models, expected 1. Cleaning up duplicates.")
            // Keep the first one, delete the rest
            for user in users.dropFirst() {
                context.delete(user)
            }
            try context.save()
        }

        return users.first
    }

    public func setUserLoggedIn(userId: String) async throws {
        // Ensure singleton pattern - should only ever be one User
        let descriptor = FetchDescriptor<User>()
        let allUsers = try context.fetch(descriptor)

        if let existingUser = allUsers.first {
            // Update existing user
            existingUser.isLoggedIn = true
            existingUser.userId = userId

            // Clean up any duplicate Users (shouldn't happen, but safety check)
            if allUsers.count > 1 {
                Logger.swiftDataManager.debug("⚠️ SwiftDataManager: Found \(allUsers.count) User models during login, removing duplicates")
                for duplicate in allUsers.dropFirst() {
                    context.delete(duplicate)
                }
            }
        } else {
            // Create new user
            let newUser = User(isLoggedIn: true, userId: userId)
            context.insert(newUser)
        }
        try context.save()

        // Emit login state change to stream
        loginStateContinuation.yield(true)
    }
    
    public func setUserLoggedOut() async throws {
        defer { loginStateContinuation.yield(false) }

        if let existingUser = try await getCurrentUser() {
            existingUser.isLoggedIn = false
            try context.save()
        }

        // Clear Apple user ID from Keychain
        do {
            try await appleUserIDStore.deleteAppleUserID()
        } catch {
            // Log but don't fail - user is still logged out in SwiftData
            Logger.swiftDataManager.error("Failed to delete Apple user ID from Keychain: \(error)")
        }

        // Clear all cached data
        do {
            try await clearAllCacheForLogout()
        } catch {
            // Log but don't fail - user is still logged out
            CrashLogger.log("Failed to clear cache during logout: \(error)", to: .swiftDataManager)
        }
    }
    
    public func isUserLoggedIn() async -> Bool {
        guard let user = try? await getCurrentUser() else { return false }
        return user.isLoggedIn
    }

    public func getCurrentUserId() async throws -> String? {
        guard let user = try await getCurrentUser(), user.isLoggedIn else { return nil }
        return user.userId
    }

    // MARK: - Recent Albums Management

    public func getRecentAlbums() async throws -> [AppleMusicAlbumData] {
        let descriptor = FetchDescriptor<RecentAlbum>(
            sortBy: [SortDescriptor(\.addedAt, order: .reverse)]
        )
        let recentAlbums = try context.fetch(descriptor)

        // Return only the first 5
        return Array(recentAlbums.prefix(5)).compactMap { $0.toAppleMusicAlbumData() }
    }

    public func saveRecentAlbum(_ album: AppleMusicAlbumData) async throws {
        // Extract albumId to avoid Sendable issues with Predicate
        let albumId = album.id

        // Check if album already exists
        let descriptor = FetchDescriptor<RecentAlbum>(
            predicate: #Predicate { $0.id == albumId }
        )

        if let existingAlbum = try context.fetch(descriptor).first {
            // Update the addedAt timestamp to move it to the top
            existingAlbum.appleMusicAlbumData = album
            existingAlbum.addedAt = now()
        } else {
            // Add new recent album
            guard let recentAlbum = RecentAlbum(id: album.id, appleMusicAlbumData: album) else { return }
            recentAlbum.addedAt = now()
            context.insert(recentAlbum)
        }

        try context.save()

        // Keep only the most recent 5
        let allDescriptor = FetchDescriptor<RecentAlbum>(
            sortBy: [SortDescriptor(\.addedAt, order: .reverse)]
        )
        let allRecent = try context.fetch(allDescriptor)

        // Delete albums beyond the first 5
        if allRecent.count > 5 {
            for recentAlbum in allRecent.dropFirst(5) {
                context.delete(recentAlbum)
            }
            try context.save()
        }
    }

    public func clearRecentAlbums() async throws {
        try context.delete(model: RecentAlbum.self)
        try context.save()
    }

    // MARK: - Listening history

    public func getCachedHistory(player: MusicPlayer, userId: String?) async throws -> [AppleMusicAlbumData]? {
        guard let history = try context.fetch(FetchDescriptor<CachedHistory>()).first,
              history.player == player.rawValue, history.userId == userId,
              history.loadedAt > now().addingTimeInterval(-86400) else { return nil }
        return history.albums
    }

    public func cacheHistory(_ albums: [AppleMusicAlbumData], player: MusicPlayer, userId: String?) async throws {
        let data = try JSONEncoder().encode(albums)
        try context.delete(model: CachedHistory.self)
        context.insert(CachedHistory(player: player.rawValue, userId: userId, loadedAt: now(), albumsData: data))
        try context.save()
    }
}
