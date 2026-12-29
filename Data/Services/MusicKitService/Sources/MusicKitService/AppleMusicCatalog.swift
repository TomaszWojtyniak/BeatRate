//
//  AppleMusicCatalog.swift
//  MusicKitService
//

import Analytics
import Foundation
import Models

/// The Apple Music catalog as someone in the US sees it. Every album, artist and search in
/// the app comes from here, so all users share one catalog and one id per album.
package actor AppleMusicCatalog {
    private let dataSource: any AppleMusicDataSource
    /// The country of the user's account, cached for the actor's lifetime.
    private var cachedCountry: String?

    package init(dataSource: any AppleMusicDataSource) {
        self.dataSource = dataSource
    }

    // MARK: - Albums

    /// The album under `id`, also when `id` is from another country's catalog. It keeps the
    /// id it was asked for: ratings and lists are stored under it.
    package func album(id: String) async throws -> AppleMusicAlbumData? {
        async let ownTracks = tracks(albumId: id)

        guard let resource = try await resource(albumId: id) else { return nil }

        let loadedTracks: [Track]?
        do {
            if resource.id == id {
                loadedTracks = try await ownTracks
            } else {
                loadedTracks = try await tracks(albumId: resource.id)
            }
        } catch {
            CrashLogger.log("Failed to fetch tracks for album \(id): \(error)", to: .musicService)
            loadedTracks = nil
        }
        return await albumData(resource, id: id, tracks: loadedTracks)
    }

    /// The albums with `ids` from any country, in order, under their US ids. The ones the US
    /// catalog does not have are left out.
    package func albums(ids: [String]) async throws -> [AppleMusicAlbumData] {
        guard !ids.isEmpty else { return [] }
        let found = Dictionary(try await albumResources(AppleMusicAPI.albums(ids: ids)).map { ($0.id, $0) },
                               uniquingKeysWith: { first, _ in first })
        var albums: [AppleMusicAlbumData] = []
        for id in ids {
            var resource = found[id]
            if resource == nil { resource = try await equivalent(ofAlbumId: id) }
            guard let resource, !albums.contains(where: { $0.id == resource.id }) else { continue }
            albums.append(await albumData(resource))
        }
        return albums
    }

    private func resource(albumId id: String) async throws -> AppleMusicAlbumResource? {
        if let album = try await albumResources(AppleMusicAPI.album(id: id)).first { return album }
        return try await equivalent(ofAlbumId: id)
    }

    private func equivalent(ofAlbumId id: String) async throws -> AppleMusicAlbumResource? {
        try await albumResources(AppleMusicAPI.albumEquivalents(id: id)).first
    }

    private func albumResources(_ url: URL) async throws -> [AppleMusicAlbumResource] {
        try await load(AppleMusicPage<AppleMusicAlbumResource>.self, url)?.data ?? []
    }

    /// An album's tracks, following pagination until the full list is collected.
    package func tracks(albumId: String) async throws -> [Track] {
        var tracks: [Track] = []
        var nextURL: URL? = AppleMusicAPI.albumTracks(albumId: albumId)

        while let url = nextURL {
            guard let page = try await load(AppleMusicTracksPage.self, url) else { break }
            tracks.append(contentsOf: page.tracks)
            nextURL = page.next.flatMap(AppleMusicAPI.nextPage)
        }
        return tracks
    }

    // MARK: - Artists

    package func artist(id: String) async throws -> AppleMusicArtistData? {
        guard let artist = try await load(AppleMusicPage<AppleMusicArtistResource>.self, AppleMusicAPI.artist(id: id))?.data.first
        else { return nil }

        async let albums = allPages(from: artist.views?.fullAlbums)
        async let singles = allPages(from: artist.views?.singles)
        var latestRelease: AppleMusicAlbumData?
        if let latest = artist.views?.latestRelease?.data.first { latestRelease = await albumData(latest) }

        return try await artistData(artist, albums: albums, singles: singles, latestRelease: latestRelease)
    }

    package func artist(albumId: String) async throws -> AppleMusicArtistData? {
        guard let artistId = try await resource(albumId: albumId)?.relationships?.artists?.data.first?.id else { return nil }
        return try await artist(id: artistId)
    }

    private func allPages(from first: AppleMusicPage<AppleMusicAlbumResource>?) async throws -> [AppleMusicAlbumData] {
        var resources = first?.data ?? []
        var next = first?.next
        var pageCount = 1
        while let url = next.flatMap(AppleMusicAPI.nextPage), pageCount < AppleMusicAPI.Limit.discographyPages {
            guard let page = try await load(AppleMusicPage<AppleMusicAlbumResource>.self, url) else { break }
            resources.append(contentsOf: page.data)
            next = page.next
            pageCount += 1
        }
        return await albumData(resources)
    }

    // MARK: - Search

    package func searchAlbums(term: String) async throws -> [AppleMusicAlbumData] {
        try await search(term: term, types: [.albums]).albums
    }

    package func search(term: String) async throws -> MusicSearchResults {
        try await search(term: term, types: [.albums, .artists])
    }

    private func search(term: String, types: [AppleMusicAPI.SearchType]) async throws -> MusicSearchResults {
        guard !term.isEmpty,
              let results = try await load(AppleMusicSearchResponse.self, AppleMusicAPI.search(term: term, types: types))?.results
        else { return .empty }
        let albums = await albumData(results.albums?.data ?? [])
        let artists = (results.artists?.data ?? []).map { artistData($0) }
        return MusicSearchResults(albums: albums, artists: artists)
    }

    // MARK: - Loading and mapping

    /// Nil when the catalog does not have it.
    private func load<T: Decodable & Sendable>(_ type: T.Type, _ url: URL) async throws -> T? {
        do {
            return try JSONDecoder().decode(type, from: try await dataSource.data(for: URLRequest(url: url)))
        } catch is AppleMusicNotFoundError {
            return nil
        }
    }

    private func albumData(_ resources: [AppleMusicAlbumResource]) async -> [AppleMusicAlbumData] {
        var albums: [AppleMusicAlbumData] = []
        for resource in resources { albums.append(await albumData(resource)) }
        return albums
    }

    private func albumData(_ resource: AppleMusicAlbumResource, id: String? = nil, tracks: [Track]? = nil) async -> AppleMusicAlbumData {
        let attributes = resource.attributes
        return AppleMusicAlbumData(
            id: id ?? resource.id,
            title: attributes.name,
            artist: attributes.artistName,
            coverUrl: attributes.artwork?.sized,
            releaseDate: AppleMusicReleaseDate.date(attributes.releaseDate),
            genre: attributes.genreNames?.first,
            tracks: tracks,
            recordLabel: attributes.recordLabel,
            copyright: attributes.copyright,
            appleMusicUrl: await playable(attributes.url)
        )
    }

    private func artistData(_ resource: AppleMusicArtistResource, albums: [AppleMusicAlbumData]? = nil,
                            singles: [AppleMusicAlbumData]? = nil, latestRelease: AppleMusicAlbumData? = nil) -> AppleMusicArtistData {
        AppleMusicArtistData(
            id: resource.id,
            name: resource.attributes.name,
            imageUrl: resource.attributes.artwork?.sized,
            genres: resource.attributes.genreNames ?? [],
            appleMusicUrl: resource.attributes.url.flatMap { URL(string: $0) },
            albums: albums,
            singles: singles,
            latestRelease: latestRelease
        )
    }

    /// The link in the user's own country: the Music app plays only what their account can.
    private func playable(_ link: String?) async -> URL? {
        guard let link else { return nil }
        guard let country = await country() else { return URL(string: link) }
        return URL(string: link.replacing("music.apple.com/\(AppleMusicAPI.storefront)/", with: "music.apple.com/\(country)/"))
    }

    private func country() async -> String? {
        if cachedCountry == nil { cachedCountry = try? await dataSource.countryCode() }
        return cachedCountry
    }
}
