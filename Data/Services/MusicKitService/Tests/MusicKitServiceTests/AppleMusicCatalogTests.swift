import Foundation
import Models
import Testing
@testable import MusicKitService

struct AppleMusicCatalogTests {

    // MARK: - Albums

    @Test func `an album carries everything its page shows`() async throws {
        let catalog = AppleMusicCatalog(dataSource: StubAppleMusicDataSource([
            AppleMusicAPI.albums(ids: ["1440857781"]): CatalogFixture.page([#"""
            {"id":"1440857781","type":"albums","attributes":{
              "name":"Blonde","artistName":"Frank Ocean","genreNames":["R&B/Soul","Music"],
              "releaseDate":"2016-08-20","recordLabel":"Boys Don't Cry","copyright":"℗ 2016 Boys Don't Cry",
              "url":"https://music.apple.com/us/album/blonde/1440857781",
              "artwork":{"url":"https://is1.mzstatic.com/image/{w}x{h}bb.jpg","width":3000,"height":3000}
            }}
            """#]),
            AppleMusicAPI.albumTracks(albumId: "1440857781"): CatalogFixture.tracks(["Nikes"]),
        ]))

        let album = try #require(try await catalog.album(id: "1440857781"))

        #expect(album.id == "1440857781")
        #expect(album.title == "Blonde")
        #expect(album.artist == "Frank Ocean")
        #expect(album.genre == "R&B/Soul")
        #expect(album.recordLabel == "Boys Don't Cry")
        #expect(album.copyright == "℗ 2016 Boys Don't Cry")
        #expect(album.coverUrl?.absoluteString == "https://is1.mzstatic.com/image/300x300bb.jpg")
        #expect(album.appleMusicUrl?.absoluteString == "https://music.apple.com/us/album/blonde/1440857781")
        #expect(album.releaseDate == Date(timeIntervalSince1970: 1_471_694_400)) // noon GMT
        #expect(album.tracks?.map(\.title) == ["Nikes"])
    }

    @Test func `the link is the one of the user's own country, also when the album has another id there`() async throws {
        let catalog = AppleMusicCatalog(dataSource: StubAppleMusicDataSource([
            AppleMusicAPI.albums(ids: ["1"]): CatalogFixture.page([CatalogFixture.album("1")]),
            AppleMusicAPI.albums(ids: ["1"], country: "pl"): CatalogFixture.page([CatalogFixture.album("1", country: "pl")]),
            AppleMusicAPI.albums(ids: ["2"]): CatalogFixture.page([CatalogFixture.album("2")]),
            AppleMusicAPI.albumEquivalents(id: "2", country: "pl"): CatalogFixture.page([CatalogFixture.album("pl2", country: "pl")]),
            AppleMusicAPI.albums(ids: ["3"]): CatalogFixture.page([CatalogFixture.album("3")]),
        ], country: "pl"))

        #expect(try await catalog.album(id: "1")?.appleMusicUrl?.absoluteString == CatalogFixture.link("1", country: "pl"))
        #expect(try await catalog.album(id: "2")?.appleMusicUrl?.absoluteString == CatalogFixture.link("pl2", country: "pl"))
        // Not in the user's country at all.
        #expect(try await catalog.album(id: "3")?.appleMusicUrl?.absoluteString == CatalogFixture.link("3"))
    }

    @Test(arguments: [nil, "pl"])
    func `without the user's country the link stays American`(country: String?) async throws {
        let catalog = AppleMusicCatalog(dataSource: StubAppleMusicDataSource(
            [AppleMusicAPI.albums(ids: ["1"]): CatalogFixture.page([CatalogFixture.album("1")])],
            failing: [AppleMusicAPI.albums(ids: ["1"], country: "pl")], country: country))

        #expect(try await catalog.album(id: "1")?.appleMusicUrl?.absoluteString == CatalogFixture.link("1"))
    }

    // One request per album made Apple refuse some, and they went missing from Home.
    @Test func `albums asked for together share a request`() async throws {
        let dataSource = StubAppleMusicDataSource(fallback: CatalogFixture.page((0..<30).map {
            CatalogFixture.album("\($0)", tracks: CatalogFixture.tracks(["One"]))
        }))
        let catalog = AppleMusicCatalog(dataSource: dataSource, batchWindow: .milliseconds(300))

        let loaded = try await withThrowingTaskGroup(of: AppleMusicAlbumData?.self) { group in
            for id in 0..<30 { group.addTask { try await catalog.album(id: "\(id)") } }
            return try await group.reduce(into: Set<String>()) { if let album = $1, album.tracks?.count == 1 { $0.insert(album.id) } }
        }

        #expect(loaded.count == 30)
        #expect(await dataSource.requestedURLs.count == 2) // 25 and 5
    }

    @Test func `albums asked for together each get their own country's link`() async throws {
        let us = (1...3).map { CatalogFixture.album("\($0)", tracks: CatalogFixture.tracks(["One"])) }
        let catalog = AppleMusicCatalog(dataSource: StubAppleMusicDataSource([
            AppleMusicAPI.albums(ids: ["1", "2", "3"]): CatalogFixture.page(us),
            AppleMusicAPI.albums(ids: ["1", "2", "3"], country: "pl"): CatalogFixture.page([CatalogFixture.album("1", country: "pl")]),
            AppleMusicAPI.albumEquivalents(id: "2", country: "pl"): CatalogFixture.page([CatalogFixture.album("pl2", country: "pl")]),
            AppleMusicAPI.albumEquivalents(id: "3", country: "pl"): CatalogFixture.page([CatalogFixture.album("pl3", country: "pl")]),
        ], country: "pl"), batchWindow: .milliseconds(300))

        // Asked for in order, so the batch's request is the one above.
        let first = Task { try await catalog.album(id: "1") }
        try await Task.sleep(for: .milliseconds(30))
        let second = Task { try await catalog.album(id: "2") }
        try await Task.sleep(for: .milliseconds(30))
        let third = Task { try await catalog.album(id: "3") }

        #expect(try await first.value?.appleMusicUrl?.absoluteString == CatalogFixture.link("1", country: "pl"))
        #expect(try await second.value?.appleMusicUrl?.absoluteString == CatalogFixture.link("pl2", country: "pl"))
        #expect(try await third.value?.appleMusicUrl?.absoluteString == CatalogFixture.link("pl3", country: "pl"))
    }

    @Test func `a refused request is tried again`() async throws {
        let pages = [AppleMusicAPI.albums(ids: ["1"]): CatalogFixture.page([CatalogFixture.album("1", tracks: CatalogFixture.tracks([]))])]
        let patient = AppleMusicCatalog(dataSource: StubAppleMusicDataSource(pages, throttled: 2), retryDelays: [.zero, .zero])
        let impatient = AppleMusicCatalog(dataSource: StubAppleMusicDataSource(pages, throttled: 2), retryDelays: [.zero])

        #expect(try await patient.album(id: "1")?.id == "1")
        await #expect(throws: AppleMusicThrottledError.self) { try await impatient.album(id: "1") }
    }

    // Rated under the id of the user's own country before the app showed the US catalog.
    @Test func `an id from another country finds the US album and keeps its id`() async throws {
        let catalog = AppleMusicCatalog(dataSource: StubAppleMusicDataSource([
            AppleMusicAPI.albumEquivalents(id: "pl1"): CatalogFixture.page([CatalogFixture.album("us1", title: "21")]),
            AppleMusicAPI.albumTracks(albumId: "us1"): CatalogFixture.tracks(["Rolling in the Deep"]),
        ]))

        let album = try #require(try await catalog.album(id: "pl1"))

        #expect(album.id == "pl1")
        #expect(album.title == "21")
        #expect(album.tracks?.map(\.title) == ["Rolling in the Deep"])
    }

    @Test func `an album the US does not have is nil`() async throws {
        #expect(try await AppleMusicCatalog(dataSource: StubAppleMusicDataSource()).album(id: "1") == nil)
    }

    @Test func `tracks that fail to load do not lose the album`() async throws {
        let catalog = AppleMusicCatalog(dataSource: StubAppleMusicDataSource(
            [AppleMusicAPI.albums(ids: ["1"]): CatalogFixture.page([CatalogFixture.album("1")])],
            failing: [AppleMusicAPI.albumTracks(albumId: "1")]))

        let album = try #require(try await catalog.album(id: "1"))

        #expect(album.tracks == nil)
    }

    @Test func `a failed request is not a missing album`() async {
        let catalog = AppleMusicCatalog(dataSource: StubAppleMusicDataSource(failing: [AppleMusicAPI.albums(ids: ["1"])]))

        await #expect(throws: StubError.self) { try await catalog.album(id: "1") }
    }

    @Test func `a history keeps its order under US ids and drops what the US lacks`() async throws {
        let ids = ["b", "pl", "gone", "a", "pl2"]
        let catalog = AppleMusicCatalog(dataSource: StubAppleMusicDataSource([
            AppleMusicAPI.albums(ids: ids): CatalogFixture.page([CatalogFixture.album("a"), CatalogFixture.album("b")]),
            AppleMusicAPI.albumEquivalents(id: "pl"): CatalogFixture.page([CatalogFixture.album("us")]),
            AppleMusicAPI.albumEquivalents(id: "pl2"): CatalogFixture.page([CatalogFixture.album("a")]),
        ]))

        #expect(try await catalog.albums(ids: ids).map(\.id) == ["b", "us", "a"])
    }

    @Test func `an empty history asks for nothing`() async throws {
        let dataSource = StubAppleMusicDataSource()

        #expect(try await AppleMusicCatalog(dataSource: dataSource).albums(ids: []).isEmpty)
        #expect(await dataSource.requestedURLs.isEmpty)
    }

    @Test func `the user's country is looked up once`() async throws {
        let dataSource = StubAppleMusicDataSource([AppleMusicAPI.albums(ids: ["1"]): CatalogFixture.page([CatalogFixture.album("1")])])
        let catalog = AppleMusicCatalog(dataSource: dataSource)

        _ = try await catalog.album(id: "1")
        _ = try await catalog.album(id: "1")

        #expect(await dataSource.countryCodeCount == 1)
    }

    // MARK: - Tracks

    @Test func `the tracks that came with the album are followed until there is no next page`() async throws {
        let next = "/v1/catalog/us/albums/1/tracks?offset=300"
        let catalog = AppleMusicCatalog(dataSource: StubAppleMusicDataSource([
            AppleMusicAPI.albums(ids: ["1"]): CatalogFixture.page([CatalogFixture.album("1", tracks: CatalogFixture.tracks(["One"], next: next))]),
            AppleMusicAPI.nextPage(next)!: CatalogFixture.tracks(["Two"]),
        ]))

        #expect(try await catalog.album(id: "1")?.tracks?.map(\.title) == ["One", "Two"])
    }

    @Test func `tracks that came as bare ids are asked for`() async throws {
        let catalog = AppleMusicCatalog(dataSource: StubAppleMusicDataSource([
            AppleMusicAPI.albums(ids: ["1"]): CatalogFixture.page([CatalogFixture.album("1", tracks: #"{"data":[{"id":"t"}]}"#)]),
            AppleMusicAPI.albumTracks(albumId: "1"): CatalogFixture.tracks(["One"]),
        ]))

        #expect(try await catalog.album(id: "1")?.tracks?.map(\.title) == ["One"])
    }

    @Test func `a malformed answer is an error, not a missing album`() async {
        let catalog = AppleMusicCatalog(dataSource: StubAppleMusicDataSource([AppleMusicAPI.albums(ids: ["1"]): "{}"]))

        await #expect(throws: DecodingError.self) { try await catalog.album(id: "1") }
    }

    // MARK: - Artists

    @Test func `an artist comes with the discography, page after page`() async throws {
        let next = "/v1/catalog/us/artists/7/view/full-albums?offset=25"
        let views = #""full-albums":\#(CatalogFixture.page([CatalogFixture.album("a")], next: next)),"#
            + #""singles":\#(CatalogFixture.page([CatalogFixture.album("s")])),"#
            + #""latest-release":\#(CatalogFixture.page([CatalogFixture.album("l")]))"#
        let catalog = AppleMusicCatalog(dataSource: StubAppleMusicDataSource([
            AppleMusicAPI.artist(id: "7"): CatalogFixture.page([#"""
            {"id":"7","attributes":{"name":"Frank Ocean","genreNames":["R&B/Soul"],"url":"https://music.apple.com/us/artist/7",
             "artwork":{"url":"https://is1.mzstatic.com/image/{w}x{h}cc.jpg"}},"views":{\#(views)}}
            """#]),
            AppleMusicAPI.nextPage(next)!: CatalogFixture.page([CatalogFixture.album("b")]),
        ]))

        let artist = try #require(try await catalog.artist(id: "7"))

        #expect(artist.id == "7")
        #expect(artist.name == "Frank Ocean")
        #expect(artist.genres == ["R&B/Soul"])
        #expect(artist.imageUrl?.absoluteString == "https://is1.mzstatic.com/image/300x300cc.jpg")
        #expect(artist.appleMusicUrl?.absoluteString == "https://music.apple.com/us/artist/7")
        #expect(artist.albums?.map(\.id) == ["a", "b"])
        #expect(artist.singles?.map(\.id) == ["s"])
        #expect(artist.latestRelease?.id == "l")
    }

    // Huge discographies must not fan out into unbounded requests.
    @Test func `a discography stops after four pages`() async throws {
        let paths = (1...5).map { "/v1/catalog/us/artists/7/view/full-albums?offset=\($0)" }
        var pages: [URL: String] = [
            AppleMusicAPI.artist(id: "7"): CatalogFixture.page([CatalogFixture.artist(
                "7", views: #""full-albums":\#(CatalogFixture.page([CatalogFixture.album("0")], next: paths[0]))"#)]),
        ]
        for index in 0..<4 {
            pages[AppleMusicAPI.nextPage(paths[index])!] = CatalogFixture.page([CatalogFixture.album("\(index + 1)")], next: paths[index + 1])
        }
        let catalog = AppleMusicCatalog(dataSource: StubAppleMusicDataSource(pages))

        #expect(try await catalog.artist(id: "7")?.albums?.map(\.id) == ["0", "1", "2", "3"])
    }

    @Test func `a page of a discography that is gone ends it`() async throws {
        let views = #""full-albums":\#(CatalogFixture.page([CatalogFixture.album("a")], next: "/v1/gone"))"#
        let catalog = AppleMusicCatalog(dataSource: StubAppleMusicDataSource([
            AppleMusicAPI.artist(id: "7"): CatalogFixture.page([CatalogFixture.artist("7", views: views)]),
        ]))

        #expect(try await catalog.artist(id: "7")?.albums?.map(\.id) == ["a"])
    }

    @Test func `an album leads to its artist`() async throws {
        let catalog = AppleMusicCatalog(dataSource: StubAppleMusicDataSource([
            AppleMusicAPI.albums(ids: ["1"]): CatalogFixture.page([CatalogFixture.album("1", artistId: "7")]),
            AppleMusicAPI.albums(ids: ["2"]): CatalogFixture.page([CatalogFixture.album("2")]),
            AppleMusicAPI.artist(id: "7"): CatalogFixture.page([CatalogFixture.artist("7")]),
        ]))

        let artist = try #require(try await catalog.artist(albumId: "1"))

        #expect(artist.id == "7")
        #expect(artist.genres.isEmpty)
        #expect(artist.imageUrl == nil)
        #expect(artist.albums?.isEmpty == true)
        #expect(artist.latestRelease == nil)
        #expect(try await catalog.artist(albumId: "2") == nil)
        #expect(try await catalog.artist(id: "8") == nil)
    }

    // MARK: - Search

    @Test func `a search finds albums and artists`() async throws {
        let catalog = AppleMusicCatalog(dataSource: StubAppleMusicDataSource([
            AppleMusicAPI.search(term: "x", types: [.albums, .artists]):
                #"{"results":{"albums":\#(CatalogFixture.page([CatalogFixture.album("1")])),"artists":\#(CatalogFixture.page([CatalogFixture.artist("7")]))}}"#,
            AppleMusicAPI.search(term: "x", types: [.albums]):
                #"{"results":{"albums":\#(CatalogFixture.page([CatalogFixture.album("2")]))}}"#,
        ]))

        let results = try await catalog.search(term: "x")

        #expect(results.albums.map(\.id) == ["1"])
        #expect(results.artists.map(\.id) == ["7"])
        #expect(try await catalog.searchAlbums(term: "x").map(\.id) == ["2"])
    }

    @Test func `a search without matches is empty`() async throws {
        let catalog = AppleMusicCatalog(dataSource: StubAppleMusicDataSource([
            AppleMusicAPI.search(term: "zzz", types: [.albums, .artists]): #"{"results":{}}"#,
        ]))

        #expect(try await catalog.search(term: "zzz") == .empty)
    }

    @Test func `an empty search term does not hit the catalog`() async throws {
        let dataSource = StubAppleMusicDataSource()
        let catalog = AppleMusicCatalog(dataSource: dataSource)

        #expect(try await catalog.searchAlbums(term: "").isEmpty)
        #expect(try await catalog.search(term: "") == .empty)
        #expect(await dataSource.requestedURLs.isEmpty)
    }
}

struct AppleMusicReleaseDateTests {
    @Test(arguments: [("2016-08-20", 1_471_694_400.0), ("1973", 94_737_600), ("1973-03", 99_835_200)])
    func `a full or partial date is noon of its first day`(text: String, seconds: Double) {
        #expect(AppleMusicReleaseDate.date(text) == Date(timeIntervalSince1970: seconds))
    }

    @Test(arguments: [nil, "", "soon"])
    func `anything else is no date`(text: String?) {
        #expect(AppleMusicReleaseDate.date(text) == nil)
    }
}

@MainActor
struct MusicAuthorizationResultTests {
    @Test func `authorization result carries status and subscription`() {
        let result = MusicAuthorizationResult(status: .denied, hasSubscription: false)

        #expect(result.status == .denied)
        #expect(!result.hasSubscription)
    }
}
