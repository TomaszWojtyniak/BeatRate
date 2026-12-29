//
//  AppleMusicAPI.swift
//  MusicKitService
//
//  Created by Tomasz Wojtyniak on 10/06/2026.
//

import Foundation

/// The Apple Music API endpoints and page limits the catalog uses. MusicKit's typed
/// requests always read the storefront of the user's own account, so the catalog goes
/// through these instead. Force-unwraps of known-valid URL literals live only in this file.
nonisolated package enum AppleMusicAPI {

    /// Everyone sees the US catalog, in English, whatever their account's country or language.
    package static let storefront = "us"

    // MARK: - Endpoints

    private static let base = URL(string: "https://api.music.apple.com")!

    private static func catalog(_ path: String, _ parameters: [URLQueryItem] = []) -> URL {
        base.appending(path: "v1/catalog/\(storefront)/\(path)")
            .appending(queryItems: parameters + [URLQueryItem(name: "l", value: "en-US")])
    }

    package static func album(id: String) -> URL { catalog("albums/\(id)") }

    package static func albums(ids: [String]) -> URL {
        catalog("albums", [URLQueryItem(name: "ids", value: ids.joined(separator: ","))])
    }

    /// The storefront's own version of an album known by its id in another country.
    package static func albumEquivalents(id: String) -> URL {
        catalog("albums", [URLQueryItem(name: "filter[equivalents]", value: id)])
    }

    /// `albums/{id}/tracks` relationship endpoint, first page.
    package static func albumTracks(albumId: String) -> URL {
        catalog("albums/\(albumId)/tracks", [URLQueryItem(name: "limit", value: String(Limit.trackPage))])
    }

    /// An artist with the first page of each part of their discography.
    package static func artist(id: String) -> URL {
        catalog("artists/\(id)", [URLQueryItem(name: "views", value: "full-albums,singles,latest-release")])
    }

    package static func search(term: String, types: [SearchType]) -> URL {
        catalog("search", [
            URLQueryItem(name: "term", value: term),
            URLQueryItem(name: "types", value: types.map(\.rawValue).joined(separator: ",")),
            URLQueryItem(name: "limit", value: String(Limit.search)),
        ])
    }

    /// Pagination `next` values are server-relative paths ("/v1/catalog/...").
    package static func nextPage(_ path: String) -> URL? {
        URL(string: path, relativeTo: base)?.absoluteURL
    }

    package enum SearchType: String { case albums, artists }

    // MARK: - Fixed Values

    enum Value {
        static let explicitRating = "explicit"
    }

    // MARK: - Page Limits

    enum Limit {
        /// Maximum the relationship endpoint accepts per page.
        static let trackPage = 300
        static let search = 20
        /// Pages of a discography: huge ones must not fan out into unbounded requests.
        static let discographyPages = 4
    }
}
