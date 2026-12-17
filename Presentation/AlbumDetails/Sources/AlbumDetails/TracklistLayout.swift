//
//  TracklistLayout.swift
//  AlbumDetails
//

import Foundation
import Models

/// What the tracklist card shows: tracks in release order, collapsed to the
/// first few until expanded, grouped by disc when the album has more than one.
/// Where there is room for the whole list (iPad in landscape) it never collapses
/// and can run in columns.
public struct TracklistLayout {
    /// Number of tracks shown when collapsed.
    public static let collapsedLimit = 5

    public let tracks: [Track]
    public let isExpanded: Bool
    /// False where the whole list fits: every track shows and there is no toggle.
    public let collapses: Bool

    public init(tracks: [Track], isExpanded: Bool, collapses: Bool = true) {
        self.tracks = tracks
        self.isExpanded = isExpanded
        self.collapses = collapses
    }

    public var sortedTracks: [Track] {
        tracks.sorted {
            let lhs = ($0.discNumber ?? 1, $0.trackNumber ?? 0)
            let rhs = ($1.discNumber ?? 1, $1.trackNumber ?? 0)
            return lhs < rhs
        }
    }

    public var canCollapse: Bool {
        collapses && tracks.count > Self.collapsedLimit
    }

    public var visibleTracks: [Track] {
        guard canCollapse, !isExpanded else { return sortedTracks }
        return Array(sortedTracks.prefix(Self.collapsedLimit))
    }

    public var showsDiscHeaders: Bool {
        Set(tracks.map { $0.discNumber ?? 1 }).count > 1
    }

    public var groupedVisible: [(disc: Int, tracks: [Track])] {
        Self.grouped(visibleTracks)
    }

    /// The visible tracks in `count` columns read down, then across: the columns
    /// differ by one track at most, the longer ones first, each grouped by disc, so a
    /// disc that runs on into the next column gets its header there again. No empty
    /// columns: fewer tracks than `count` give one column per track.
    public func columns(_ count: Int) -> [[(disc: Int, tracks: [Track])]] {
        let tracks = visibleTracks
        guard count > 1, !tracks.isEmpty else { return [Self.grouped(tracks)] }
        let columnCount = min(count, tracks.count)
        let shortest = tracks.count / columnCount
        let longer = tracks.count % columnCount
        var start = 0
        return (0..<columnCount).map { column in
            let length = shortest + (column < longer ? 1 : 0)
            defer { start += length }
            return Self.grouped(Array(tracks[start..<start + length]))
        }
    }

    private static func grouped(_ tracks: [Track]) -> [(disc: Int, tracks: [Track])] {
        Dictionary(grouping: tracks, by: { $0.discNumber ?? 1 })
            .map { (disc: $0.key, tracks: $0.value) }
            .sorted { $0.disc < $1.disc }
    }

    /// `m:ss`, rounded to the nearest second.
    public static func duration(_ duration: TimeInterval) -> String {
        let total = Int(duration.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
