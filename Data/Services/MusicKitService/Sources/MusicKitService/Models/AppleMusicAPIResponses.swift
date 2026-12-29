//
//  AppleMusicAPIResponses.swift
//  MusicKitService
//
//  Created by Tomasz Wojtyniak on 10/06/2026.
//

import Foundation
import Models

/// Minimal shape of one page of the Apple Music API `albums/{id}/tracks` payload.
nonisolated package struct AppleMusicTracksPage: Decodable, Sendable {
    let data: [Resource]
    package let next: String?

    struct Resource: Decodable, Sendable {
        let id: String
        let attributes: Attributes

        struct Attributes: Decodable, Sendable {
            let name: String
            let trackNumber: Int?
            let discNumber: Int?
            let durationInMillis: Int?
            let contentRating: String?
        }
    }
}

nonisolated extension AppleMusicTracksPage {
    /// Tracks on this page, in release order, mapped to the app model.
    package var tracks: [Track] {
        data.map { resource in
            Track(
                id: resource.id,
                title: resource.attributes.name,
                trackNumber: resource.attributes.trackNumber,
                discNumber: resource.attributes.discNumber,
                duration: resource.attributes.durationInMillis.map { TimeInterval($0) / 1000 },
                isExplicit: resource.attributes.contentRating == AppleMusicAPI.Value.explicitRating
            )
        }
    }
}

/// `data` of an albums or artists request, or one page of an artist's view.
nonisolated struct AppleMusicPage<Resource: Decodable & Sendable>: Decodable, Sendable {
    let data: [Resource]
    let next: String?
}

nonisolated struct AppleMusicArtwork: Decodable, Sendable {
    /// A template with `{w}` and `{h}` in place of the size.
    let url: String

    /// Large enough for every cover the app shows.
    private static let size = "300"

    var sized: URL? {
        URL(string: url.replacing("{w}", with: Self.size).replacing("{h}", with: Self.size))
    }
}

nonisolated struct AppleMusicAlbumResource: Decodable, Sendable {
    let id: String
    let attributes: Attributes
    let relationships: Relationships?

    struct Attributes: Decodable, Sendable {
        let name: String
        let artistName: String
        let artwork: AppleMusicArtwork?
        let genreNames: [String]?
        let releaseDate: String?
        let recordLabel: String?
        let copyright: String?
        let url: String?
    }

    struct Relationships: Decodable, Sendable {
        let artists: AppleMusicPage<AppleMusicReference>?
        /// Nil when Apple sent only the ids of the tracks, or none.
        let tracks: AppleMusicTracksPage?

        enum CodingKeys: String, CodingKey { case artists, tracks }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            artists = try container.decodeIfPresent(AppleMusicPage<AppleMusicReference>.self, forKey: .artists)
            tracks = try? container.decodeIfPresent(AppleMusicTracksPage.self, forKey: .tracks)
        }
    }
}

nonisolated struct AppleMusicReference: Decodable, Sendable {
    let id: String
}

nonisolated struct AppleMusicArtistResource: Decodable, Sendable {
    let id: String
    let attributes: Attributes
    let views: Views?

    struct Attributes: Decodable, Sendable {
        let name: String
        let artwork: AppleMusicArtwork?
        let genreNames: [String]?
        let url: String?
    }

    struct Views: Decodable, Sendable {
        let fullAlbums: AppleMusicPage<AppleMusicAlbumResource>?
        let singles: AppleMusicPage<AppleMusicAlbumResource>?
        let latestRelease: AppleMusicPage<AppleMusicAlbumResource>?

        enum CodingKeys: String, CodingKey {
            case fullAlbums = "full-albums"
            case singles
            case latestRelease = "latest-release"
        }
    }
}

nonisolated struct AppleMusicSearchResponse: Decodable, Sendable {
    let results: Results

    /// A type without any match is left out.
    struct Results: Decodable, Sendable {
        let albums: AppleMusicPage<AppleMusicAlbumResource>?
        let artists: AppleMusicPage<AppleMusicArtistResource>?
    }
}

nonisolated enum AppleMusicReleaseDate {
    /// Apple sends `2016-08-20`, or only the year. Noon, so the day and the year are the
    /// same in every time zone the app formats them in.
    static func date(_ text: String?) -> Date? {
        let parts = (text ?? "").split(separator: "-").map { Int($0) }
        guard let first = parts.first, let year = first else { return nil }
        let month = parts.count > 1 ? parts[1] : 1
        let day = parts.count > 2 ? parts[2] : 1
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))
    }
}
