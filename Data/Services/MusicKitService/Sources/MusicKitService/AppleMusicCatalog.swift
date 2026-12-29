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
    /// An album as the US has it, and its link in the user's own country.
    private struct LinkedAlbum {
        let resource: AppleMusicAlbumResource
        let link: String?
    }

    private let dataSource: any AppleMusicDataSource
    /// How long to wait for more albums to ask for in the same request.
    private let batchWindow: Duration
    /// The waits before asking again when Apple refuses because of too many requests.
    private let retryDelays: [Duration]
    /// The country of the user's account, cached for the actor's lifetime.
    private var cachedCountry: String?
    private var queuedIds: [String] = []
    private var batch: Task<[String: LinkedAlbum], any Error>?

    package init(dataSource: any AppleMusicDataSource, batchWindow: Duration = .milliseconds(30),
                 retryDelays: [Duration] = [.milliseconds(500), .seconds(1), .seconds(2), .seconds(4)]) {
        self.dataSource = dataSource
        self.batchWindow = batchWindow
        self.retryDelays = retryDelays
    }

    // MARK: - Albums

    /// The album under `id`, also when `id` is from another country's catalog. It keeps the
    /// id it was asked for: ratings and lists are stored under it.
    package func album(id: String) async throws -> AppleMusicAlbumData? {
        guard let album = try await linkedAlbum(id: id) else { return nil }

        let loadedTracks: [Track]?
        do {
            loadedTracks = try await tracks(of: album.resource)
        } catch {
            CrashLogger.log("Failed to fetch tracks for album \(id): \(error)", to: .musicService)
            loadedTracks = nil
        }
        return albumData(album.resource, id: id, link: album.link, tracks: loadedTracks)
    }

    private func linkedAlbum(id: String) async throws -> LinkedAlbum? {
        if let album = try await batched(id) { return album }
        guard let resource = try await equivalent(ofAlbumId: id) else { return nil }
        return await linked([resource], own: ownAlbums(ids: [resource.id])).first
    }

    /// Screens ask for albums one by one, many at a time, and Apple refuses bursts of
    /// requests: the ones asked for within `batchWindow` share a request.
    private func batched(_ id: String) async throws -> LinkedAlbum? {
        queuedIds.append(id)
        if let batch { return try await batch.value[id] }
        let started = Task {
            try await Task.sleep(for: batchWindow)
            return try await loadQueued()
        }
        batch = started
        return try await started.value[id]
    }

    private func loadQueued() async throws -> [String: LinkedAlbum] {
        let ids = queuedIds.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        queuedIds = []
        batch = nil
        var albums: [String: LinkedAlbum] = [:]
        for start in stride(from: 0, to: ids.count, by: AppleMusicAPI.Limit.albumBatch) {
            let part = Array(ids[start..<min(start + AppleMusicAPI.Limit.albumBatch, ids.count)])
            for album in try await linkedAlbums(ids: part) {
                albums[album.resource.id] = album
            }
        }
        return albums
    }

    /// The US albums and the ones of the user's own country, asked for at the same time.
    private func linkedAlbums(ids: [String]) async throws -> [LinkedAlbum] {
        async let own = ownAlbums(ids: ids)
        let resources = try await albumResources(AppleMusicAPI.albums(ids: ids))
        return await linked(resources, own: own)
    }

    /// The albums in the user's own country, or nil when that is the US or could not be loaded.
    private func ownAlbums(ids: [String]) async -> [AppleMusicAlbumResource]? {
        guard let country = await country(), country != AppleMusicAPI.storefront else { return nil }
        return try? await albumResources(AppleMusicAPI.albums(ids: ids, country: country))
    }

    /// Adds the link the user's account can play. The US link stays when there is none.
    private func linked(_ resources: [AppleMusicAlbumResource], own: [AppleMusicAlbumResource]?) async -> [LinkedAlbum] {
        guard let own else { return resources.map { LinkedAlbum(resource: $0, link: $0.attributes.url) } }
        var links = Dictionary(own.compactMap { album in album.attributes.url.map { (album.id, $0) } },
                               uniquingKeysWith: { first, _ in first })
        // Some albums have another id in every country.
        let elsewhere = resources.map(\.id).filter { links[$0] == nil }
        await withTaskGroup(of: (String, String?).self) { group in
            for id in elsewhere { group.addTask { (id, await self.ownLink(ofAlbumId: id)) } }
            for await (id, link) in group { links[id] = link }
        }
        return resources.map { LinkedAlbum(resource: $0, link: links[$0.id] ?? $0.attributes.url) }
    }

    private func ownLink(ofAlbumId id: String) async -> String? {
        guard let country = await country() else { return nil }
        return try? await albumResources(AppleMusicAPI.albumEquivalents(id: id, country: country)).first?.attributes.url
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
            albums.append(albumData(resource))
        }
        return albums
    }

    private func equivalent(ofAlbumId id: String) async throws -> AppleMusicAlbumResource? {
        try await albumResources(AppleMusicAPI.albumEquivalents(id: id)).first
    }

    private func albumResources(_ url: URL) async throws -> [AppleMusicAlbumResource] {
        try await load(AppleMusicPage<AppleMusicAlbumResource>.self, url)?.data ?? []
    }

    /// An album's tracks, following pagination until the full list is collected. The album
    /// brings the first page itself; it is asked for only when it did not.
    private func tracks(of album: AppleMusicAlbumResource) async throws -> [Track] {
        var tracks: [Track] = []
        var nextURL: URL? = AppleMusicAPI.albumTracks(albumId: album.id)
        if let first = album.relationships?.tracks {
            tracks = first.tracks
            nextURL = first.next.flatMap(AppleMusicAPI.nextPage)
        }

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
        if let latest = artist.views?.latestRelease?.data.first { latestRelease = albumData(latest) }

        return try await artistData(artist, albums: albums, singles: singles, latestRelease: latestRelease)
    }

    package func artist(albumId: String) async throws -> AppleMusicArtistData? {
        guard let artistId = try await linkedAlbum(id: albumId)?.resource.relationships?.artists?.data.first?.id else { return nil }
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
        return resources.map { albumData($0) }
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
        let albums = (results.albums?.data ?? []).map { albumData($0) }
        let artists = (results.artists?.data ?? []).map { artistData($0) }
        return MusicSearchResults(albums: albums, artists: artists)
    }

    // MARK: - Loading and mapping

    /// Nil when the catalog does not have it.
    private func load<T: Decodable & Sendable>(_ type: T.Type, _ url: URL) async throws -> T? {
        for delay in retryDelays {
            do {
                return try await loadOnce(type, url)
            } catch is AppleMusicThrottledError {
                try await Task.sleep(for: delay)
            }
        }
        return try await loadOnce(type, url)
    }

    private func loadOnce<T: Decodable & Sendable>(_ type: T.Type, _ url: URL) async throws -> T? {
        do {
            return try JSONDecoder().decode(type, from: try await dataSource.data(for: URLRequest(url: url)))
        } catch is AppleMusicNotFoundError {
            return nil
        }
    }

    private func albumData(_ resource: AppleMusicAlbumResource, id: String? = nil, link: String? = nil,
                           tracks: [Track]? = nil) -> AppleMusicAlbumData {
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
            appleMusicUrl: (link ?? attributes.url).flatMap { URL(string: $0) }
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

    private func country() async -> String? {
        if cachedCountry == nil { cachedCountry = try? await dataSource.countryCode() }
        return cachedCountry
    }
}
