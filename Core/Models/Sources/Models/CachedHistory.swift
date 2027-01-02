//
//  CachedHistory.swift
//  Models
//

import SwiftData
import OSLog
import Foundation

/// The listening history Home shows, and whose it is. There is at most one.
@Model
public final class CachedHistory {
    public var player: String
    public var userId: String?
    public var loadedAt: Date
    @Attribute(.externalStorage) public var albumsData: Data

    public init(player: String, userId: String?, loadedAt: Date, albumsData: Data) {
        self.player = player
        self.userId = userId
        self.loadedAt = loadedAt
        self.albumsData = albumsData
    }

    /// Nil rather than a trap on an unreadable blob — see `CachedAlbum`.
    @MainActor
    public var albums: [AppleMusicAlbumData]? {
        do {
            return try JSONDecoder().decode([AppleMusicAlbumData].self, from: albumsData)
        } catch {
            Self.log.error("Discarding undecodable listening history: \(error)")
            return nil
        }
    }

    fileprivate static let log = Logger(subsystem: "BeatRate", category: "modelCache")
}
