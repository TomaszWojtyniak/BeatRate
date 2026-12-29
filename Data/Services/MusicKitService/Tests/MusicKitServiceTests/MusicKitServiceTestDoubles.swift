import Foundation
@testable import MusicKitService

struct StubError: Error {}

/// Serves canned Apple Music API answers by URL; anything else is not in the catalog.
actor StubAppleMusicDataSource: AppleMusicDataSource {
    private let pages: [String: Data]
    private let failing: Set<String>
    private let country: String?
    private(set) var requestedURLs: [URL] = []
    private(set) var countryCodeCount = 0

    init(_ pages: [URL: String] = [:], failing: [URL] = [], country: String? = "pl") {
        self.pages = Dictionary(uniqueKeysWithValues: pages.map { ($0.key.absoluteString, Data($0.value.utf8)) })
        self.failing = Set(failing.map(\.absoluteString))
        self.country = country
    }

    func data(for request: URLRequest) async throws -> Data {
        guard let url = request.url else { throw StubError() }
        requestedURLs.append(url)
        if failing.contains(url.absoluteString) { throw StubError() }
        guard let page = pages[url.absoluteString] else { throw AppleMusicNotFoundError() }
        return page
    }

    func countryCode() async throws -> String {
        countryCodeCount += 1
        guard let country else { throw StubError() }
        return country
    }
}

enum CatalogFixture {
    static func album(_ id: String, title: String = "T", artistId: String? = nil) -> String {
        let artists = artistId.map { #","relationships":{"artists":{"data":[{"id":"\#($0)"}]}}"# } ?? ""
        return #"{"id":"\#(id)","attributes":{"name":"\#(title)","artistName":"A"}\#(artists)}"#
    }

    static func artist(_ id: String, views: String? = nil) -> String {
        #"{"id":"\#(id)","attributes":{"name":"N"}\#(views.map { #","views":{\#($0)}"# } ?? "")}"#
    }

    static func page(_ resources: [String], next: String? = nil) -> String {
        #"{"data":[\#(resources.joined(separator: ","))]\#(next.map { #","next":"\#($0)""# } ?? "")}"#
    }

    static func tracks(_ names: [String], next: String? = nil) -> String {
        page(names.map { #"{"id":"\#($0)","attributes":{"name":"\#($0)"}}"# }, next: next)
    }
}
