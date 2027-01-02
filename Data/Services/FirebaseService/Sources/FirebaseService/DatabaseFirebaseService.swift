//
//  DatabaseFirebaseService.swift
//  FirebaseService
//
//  Created by Tomasz Wojtyniak on 29/07/2025.
//

import Foundation
import Analytics
import OSLog
import Models

public protocol DatabaseFirebaseServiceProtocol: Sendable {
    func fetchSections() async throws -> [FirebaseAlbumSection]
    func fetchAlbumData(albumId: String) async throws -> FirebaseAlbumData?
    func getUserRating(userId: String, albumId: String) async throws -> Double?
    func getUserRatedAlbumIds(userId: String) async throws -> [String]
    func getAllUserRatings(userId: String) async throws -> [String: Double]
    func getUserRatingsSorted(userId: String) async throws -> [(albumId: String, rating: Double)]
    func saveUserRating(userId: String, albumId: String, rating: Double, albumMetadata: (artist: String, title: String)?) async throws -> (avgRating: Double, ratingCount: Int)
    func removeUserRating(userId: String, albumId: String) async throws -> (avgRating: Double, ratingCount: Int)
    func getUserProfile(userId: String) async throws -> FirebaseUserProfile?
    func saveUserProfile(userId: String, profile: FirebaseUserProfile) async throws
    func getFavoriteAlbumIds(userId: String) async throws -> [String]
    func saveFavoriteAlbumIds(userId: String, albumIds: [String]) async throws
    func deleteUserData(userId: String) async throws
}

public actor DatabaseFirebaseService: DatabaseFirebaseServiceProtocol {
    let crashLogger: CrashLogger
    private let database: any RealtimeDatabase
    private let now: @Sendable () -> Date

    public init(crashLogger: CrashLogger,
         database: any RealtimeDatabase,
         now: @escaping @Sendable () -> Date = Date.init) {
        self.crashLogger = crashLogger
        self.database = database
        self.now = now
    }

    public func fetchSections() async throws -> [FirebaseAlbumSection] {
        Logger.firebaseService.info("Fetching sections from Firebase...")
        let snapshot = try await database.read("sections")

        Logger.firebaseService.debug("Snapshot exists: \(snapshot.raw != nil)")

        guard let value = snapshot.raw as? [String: Any] else {
            CrashLogger.log("No sections data found in Firebase or data format invalid", to: .firebaseService)
            return []
        }

        Logger.firebaseService.debug("Found \(value.keys.count) section keys in Firebase")

        do {
            let jsonData = try JSONSerialization.data(withJSONObject: value)
            let decoded = try JSONDecoder().decode([String: FirebaseAlbumSection].self, from: jsonData)

            let activeSections = decoded.values.filter { $0.isActive }.sorted(by: { $0.id < $1.id })
            Logger.firebaseService.info("Successfully decoded \(activeSections.count) active sections")

            return activeSections
        } catch let error as DecodingError {
            CrashLogger.log("Failed to decode sections from Firebase: \(error)", to: .firebaseService)
            switch error {
            case .keyNotFound(let key, let context):
                Logger.firebaseService.error("Missing key '\(key.stringValue)' at path: \(context.codingPath.map { $0.stringValue }.joined(separator: "."))")
            case .typeMismatch(let type, let context):
                Logger.firebaseService.error("Type mismatch for type '\(type)' at path: \(context.codingPath.map { $0.stringValue }.joined(separator: "."))")
            case .valueNotFound(let type, let context):
                Logger.firebaseService.error("Value not found for type '\(type)' at path: \(context.codingPath.map { $0.stringValue }.joined(separator: "."))")
            case .dataCorrupted(let context):
                Logger.firebaseService.error("Data corrupted at path: \(context.codingPath.map { $0.stringValue }.joined(separator: "."))")
            @unknown default:
                Logger.firebaseService.error("Unknown decoding error: \(error)")
            }
            throw error
        } catch {
            CrashLogger.log("Failed to process sections data: \(error.localizedDescription)", to: .firebaseService)
            throw error
        }
    }

    public func fetchAlbumData(albumId: String) async throws -> FirebaseAlbumData? {
        let snapshot = try await database.read("albums/\(albumId)")

        guard let value = snapshot.raw as? [String: Any] else {
            Logger.firebaseService.info("No Firebase data found for album: \(albumId)")
            return nil
        }

        let jsonData = try JSONSerialization.data(withJSONObject: value)
        let decoded = try JSONDecoder().decode(FirebaseAlbumData.self, from: jsonData)

        Logger.firebaseService.info("Fetched Firebase data for album: \(albumId)")
        return decoded
    }

    public func getUserRating(userId: String, albumId: String) async throws -> Double? {
        let snapshot = try await database.read("users/\(userId)/user_ratings/\(albumId)/rating")

        guard let rating = snapshot.raw as? Double else {
            Logger.firebaseService.info("No user rating found for user: \(userId), album: \(albumId)")
            return nil
        }

        Logger.firebaseService.info("Fetched user rating for user: \(userId), album: \(albumId)")
        return rating
    }

    public func getUserRatedAlbumIds(userId: String) async throws -> [String] {
        let snapshot = try await database.read("users/\(userId)/user_ratings")

        guard let ratingsData = snapshot.raw as? [String: Any] else {
            Logger.firebaseService.info("No rated albums found for user: \(userId)")
            return []
        }

        Logger.firebaseService.info("Fetched \(ratingsData.count) rated albums for user: \(userId)")

        // Parse ratings with timestamps, handling both old (Double) and new (Dictionary) formats
        var ratingsWithTimestamp: [(albumId: String, timestamp: TimeInterval)] = []

        for (albumId, value) in ratingsData {
            let timestamp: TimeInterval

            if let ratingDict = value as? [String: Any],
               let storedTimestamp = ratingDict["timestamp"] as? TimeInterval {
                // New format: {rating: X, timestamp: Y}
                timestamp = storedTimestamp
            } else if value is Double {
                // Old format: just the rating number (no timestamp)
                // Use a default old timestamp so these appear last
                timestamp = 0
            } else {
                Logger.firebaseService.warning("Unknown format for album \(albumId), skipping")
                continue
            }

            ratingsWithTimestamp.append((albumId: albumId, timestamp: timestamp))
        }

        // Sort by timestamp descending (newest first)
        let sortedAlbumIds = ratingsWithTimestamp
            .sorted { $0.timestamp > $1.timestamp }
            .map { $0.albumId }

        Logger.firebaseService.debug("Sorted \(sortedAlbumIds.count) albums by timestamp (newest first)")
        return sortedAlbumIds
    }

    /// Fetches every rating the user has made in a single read, returning an
    /// `albumId -> rating` map. Handles both the new `{rating, timestamp}` format
    /// and the legacy bare-`Double` format.
    public func getAllUserRatings(userId: String) async throws -> [String: Double] {
        let snapshot = try await database.read("users/\(userId)/user_ratings")

        guard let ratingsData = snapshot.raw as? [String: Any] else {
            Logger.firebaseService.info("No user ratings found for user: \(userId)")
            return [:]
        }

        var ratings: [String: Double] = [:]
        for (albumId, value) in ratingsData {
            if let ratingDict = value as? [String: Any], let rating = ratingDict["rating"] as? Double {
                ratings[albumId] = rating              // New format: {rating, timestamp}
            } else if let rating = value as? Double {
                ratings[albumId] = rating              // Legacy format: bare number
            } else {
                Logger.firebaseService.warning("Unknown rating format for album \(albumId), skipping")
            }
        }

        Logger.firebaseService.info("Fetched \(ratings.count) user ratings for user: \(userId)")
        return ratings
    }

    /// Single read of `user_ratings` returning every rating with its album id,
    /// newest-first by timestamp. Lets a caller that needs *both* the rated-album
    /// ordering and the rating values read the node once instead of twice.
    public func getUserRatingsSorted(userId: String) async throws -> [(albumId: String, rating: Double)] {
        let snapshot = try await database.read("users/\(userId)/user_ratings")

        guard let ratingsData = snapshot.raw as? [String: Any] else {
            Logger.firebaseService.info("No user ratings found for user: \(userId)")
            return []
        }

        var entries: [(albumId: String, rating: Double, timestamp: TimeInterval)] = []
        for (albumId, value) in ratingsData {
            if let dict = value as? [String: Any], let rating = dict["rating"] as? Double {
                entries.append((albumId, rating, (dict["timestamp"] as? TimeInterval) ?? 0))
            } else if let rating = value as? Double {
                entries.append((albumId, rating, 0))          // legacy bare number
            } else {
                Logger.firebaseService.warning("Unknown rating format for album \(albumId), skipping")
            }
        }

        return entries
            .sorted { $0.timestamp > $1.timestamp }
            .map { (albumId: $0.albumId, rating: $0.rating) }
    }

    public func saveUserRating(userId: String, albumId: String, rating: Double, albumMetadata: (artist: String, title: String)? = nil) async throws -> (avgRating: Double, ratingCount: Int) {
        try await ensureAlbumExists(albumId: albumId, albumMetadata: albumMetadata)

        // One atomic multi-location write, mirroring `removeUserRating`. Writing
        // the two nodes separately can half-succeed, and an `album_ratings` entry
        // with no matching user-node entry is invisible to account deletion —
        // which walks the user node — so it would outlive the account forever.
        try await database.update("", with: [
            "/users/\(userId)/user_ratings/\(albumId)": DatabaseValue([
                "rating": rating,
                "timestamp": now().timeIntervalSince1970
            ]),
            "/album_ratings/\(albumId)/\(userId)": DatabaseValue(rating)
        ])

        let stats = try await recalculateAlbumStats(albumId: albumId)

        Logger.firebaseService.info("Saved rating \(rating) for album: \(albumId). Avg: \(stats.avgRating), Count: \(stats.ratingCount)")

        return stats
    }

    /// Removes a user's rating for an album — their own entry and their
    /// contribution to the shared aggregate — then recomputes the album's stats
    /// from the ratings that remain. Returns the fresh avg/count.
    public func removeUserRating(userId: String, albumId: String) async throws -> (avgRating: Double, ratingCount: Int) {
        try await database.update("", with: [
            "/users/\(userId)/user_ratings/\(albumId)": DatabaseValue(NSNull()),
            "/album_ratings/\(albumId)/\(userId)": DatabaseValue(NSNull())
        ])

        let stats = try await recalculateAlbumStats(albumId: albumId)
        Logger.firebaseService.info("Removed rating for album: \(albumId). Avg: \(stats.avgRating), Count: \(stats.ratingCount)")
        return stats
    }

    private func ensureAlbumExists(albumId: String, albumMetadata: (artist: String, title: String)?) async throws {
        let albumPath = "albums/\(albumId)"
        let albumSnapshot = try await database.read(albumPath)

        guard albumSnapshot.raw == nil, let metadata = albumMetadata else {
            return
        }

        Logger.firebaseService.info("Creating new album in Firebase: \(albumId)")

        let newAlbumData: [String: Any] = [
            "artist": metadata.artist,
            "title": metadata.title,
            "createdAt": database.serverTimestamp().raw as Any,
            "avgRating": 0.0,
            "ratingCount": 0
        ]

        try await database.write(DatabaseValue(newAlbumData), to: albumPath)
        Logger.firebaseService.info("Created album: \(albumId) with artist: \(metadata.artist), title: \(metadata.title)")
    }

    /// Recomputes an album's aggregate from whatever ratings currently remain in
    /// `album_ratings`; an empty node zeroes the stats.
    ///
    /// Someone else can rate the album between the read and the write, and the slower of
    /// the two would then leave a total without the other's rating. So the ratings are read
    /// again after the write, and the stats written anew if they changed: whoever writes
    /// last has seen every rating.
    // ponytail: the client does it, so an app that dies in between leaves the old total until the
    // next rating; a Cloud Function on album_ratings would not.
    @discardableResult
    private func recalculateAlbumStats(albumId: String) async throws -> (avgRating: Double, ratingCount: Int) {
        var ratings = try await albumRatings(albumId: albumId)
        var stats = Self.stats(of: ratings)
        try await updateAlbumStats(albumId: albumId, avgRating: stats.avgRating, ratingCount: stats.ratingCount)

        for _ in 0..<Self.maxStatsCorrections {
            // The stats are saved by now, so a failed check does not fail the rating.
            guard let latest = try? await albumRatings(albumId: albumId), latest != ratings else { break }
            ratings = latest
            stats = Self.stats(of: ratings)
            try await updateAlbumStats(albumId: albumId, avgRating: stats.avgRating, ratingCount: stats.ratingCount)
        }
        return stats
    }

    /// Keeps an album that many people rate at once from holding up a save; each of
    /// them corrects the stats too.
    private nonisolated static let maxStatsCorrections = 3

    /// The ratings that count towards an album's aggregate, by user.
    private func albumRatings(albumId: String) async throws -> [String: Double] {
        let snapshot = try await database.read("album_ratings/\(albumId)")

        // Per-entry cast, not `as? [String: Double]`: that is all-or-nothing, so a
        // single malformed child would yield an empty list and wipe every other
        // user's contribution. Ignore 0/null entries — 0 means "not rated".
        return (snapshot.raw as? [String: Any])?
            .compactMapValues { $0 as? Double }
            .filter { $0.value > 0 } ?? [:]
    }

    private nonisolated static func stats(of ratings: [String: Double]) -> (avgRating: Double, ratingCount: Int) {
        ratings.isEmpty ? (0.0, 0) : (ratings.values.reduce(0.0, +) / Double(ratings.count), ratings.count)
    }

    /// Both numbers in one update, so nobody reads an average with another rating's count.
    private func updateAlbumStats(albumId: String, avgRating: Double, ratingCount: Int) async throws {
        try await database.update("albums/\(albumId)", with: [
            "avgRating": DatabaseValue(avgRating),
            "ratingCount": DatabaseValue(ratingCount)
        ])
    }

    public func getUserProfile(userId: String) async throws -> FirebaseUserProfile? {
        let snapshot = try await database.read("users/\(userId)/profile")

        guard let value = snapshot.raw as? [String: Any] else {
            Logger.firebaseService.info("No user profile found for user: \(userId)")
            return nil
        }

        let jsonData = try JSONSerialization.data(withJSONObject: value)
        let decoded = try JSONDecoder().decode(FirebaseUserProfile.self, from: jsonData)

        Logger.firebaseService.info("Fetched user profile for user: \(userId)")
        return decoded
    }

    public func saveUserProfile(userId: String, profile: FirebaseUserProfile) async throws {
        let userPath = "users/\(userId)"

        // Merge field by field instead of replacing the `profile` node: a writer
        // that only knows some fields (Edit Profile, sign-in) used to wipe the
        // rest, e.g. `mainMusicPlayer` and the Spotify flags. nil fields are left
        // untouched — except the names, which every writer carries and Edit
        // Profile clears by passing nil.
        let jsonData = try JSONEncoder().encode(profile)
        var fields = try JSONSerialization.jsonObject(with: jsonData) as? [String: Any] ?? [:]
        for key in ["firstName", "lastName"] where fields[key] == nil {
            fields[key] = NSNull()
        }

        var allUpdates = Dictionary(uniqueKeysWithValues: fields.map { ("profile/\($0.key)", DatabaseValue($0.value)) })

        // Check if user_ratings exists, if not create it
        let ratingsSnapshot = try await database.read("\(userPath)/user_ratings")

        if ratingsSnapshot.raw == nil {
            // Create empty user_ratings node
            allUpdates["user_ratings"] = DatabaseValue([String: Any]())
            Logger.firebaseService.info("Creating user_ratings node for user: \(userId)")
        }

        // Update all fields atomically
        try await database.update(userPath, with: allUpdates)
        Logger.firebaseService.info("Saved user profile to Firebase for user: \(userId)")
    }

    // MARK: - Favorites

    /// Reads the user's ordered favorite album IDs from `users/{uid}/favorites`.
    /// The node is always written as a contiguous array, so RTDB returns it as
    /// `[Any]`, preserving order.
    public func getFavoriteAlbumIds(userId: String) async throws -> [String] {
        let snapshot = try await database.read("users/\(userId)/favorites")

        guard let array = snapshot.raw as? [Any] else {
            Logger.firebaseService.info("No favorites found for user: \(userId)")
            return []
        }

        return array.compactMap { $0 as? String }
    }

    /// Overwrites the user's favorites with the given ordered IDs. An empty list
    /// removes the node (deletions aren't subject to `.validate` rules).
    public func saveFavoriteAlbumIds(userId: String, albumIds: [String]) async throws {
        let path = "users/\(userId)/favorites"

        if albumIds.isEmpty {
            try await database.write(DatabaseValue(nil), to: path)
        } else {
            try await database.write(DatabaseValue(albumIds), to: path)
        }
        Logger.firebaseService.info("Saved \(albumIds.count) favorites for user: \(userId)")
    }

    /// Wipes every trace of a user for account deletion: their whole `users/<id>`
    /// node (profile, ratings, favorites) plus their per-album entries in the
    /// shared `album_ratings` aggregate. The deletes go out as one atomic
    /// multi-location update; the aggregate recompute that follows does not.
    public func deleteUserData(userId: String) async throws {
        let ratedAlbumIds = try await getUserRatedAlbumIds(userId: userId)

        var updates = ["/users/\(userId)": DatabaseValue(NSNull())]
        for albumId in ratedAlbumIds {
            updates["/album_ratings/\(albumId)/\(userId)"] = DatabaseValue(NSNull())
        }

        try await database.update("", with: updates)
        Logger.firebaseService.info("Deleted RTDB data for user: \(userId) (\(ratedAlbumIds.count) album ratings)")

        // Recompute each affected album's aggregate from the ratings that remain.
        // Concurrent, because until an album's turn comes its public avg/count
        // still counts the deleted user — and if the app dies mid-pass that
        // stale total sticks until someone else rates the album.
        // Best-effort: a stale average is a data-quality issue, not a reason to
        // abort account deletion, so failures are logged and skipped.
        _ = await ratedAlbumIds.concurrentCompactMap(maxConcurrent: 8) { albumId -> Bool? in
            do {
                try await self.recalculateAlbumStats(albumId: albumId)
                return true
            } catch {
                CrashLogger.log("Failed to recompute stats for album \(albumId): \(error.localizedDescription)", to: .firebaseService)
                return nil
            }
        }
    }
}

