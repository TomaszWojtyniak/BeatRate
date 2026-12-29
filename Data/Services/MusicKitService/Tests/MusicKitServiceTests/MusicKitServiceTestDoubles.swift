import Foundation
@testable import MusicKitService

struct StubError: Error {}

/// Serves canned Apple Music API answers by URL; anything else is not in the catalog.
actor StubAppleMusicDataSource: AppleMusicDataSource {
    private let pages: [String: Data]
    private let failing: Set<String>
    /// The answer to everything without a page of its own.
    private let fallback: Data?
    private let country: String?
    /// How many requests Apple still refuses for being too many.
    private var throttled: Int
    private(set) var requestedURLs: [URL] = []
    private(set) var countryCodeCount = 0

    init(_ pages: [URL: String] = [:], failing: [URL] = [], fallback: String? = nil, country: String? = "us", throttled: Int = 0) {
        self.pages = Dictionary(uniqueKeysWithValues: pages.map { ($0.key.absoluteString, Data($0.value.utf8)) })
        self.failing = Set(failing.map(\.absoluteString))
        self.country = country
        self.throttled = throttled
        self.fallback = fallback.map { Data($0.utf8) }
    }

    func data(for request: URLRequest) async throws -> Data {
        guard let url = request.url else { throw StubError() }
        requestedURLs.append(url)
        if throttled > 0 {
            throttled -= 1
            throw AppleMusicThrottledError()
        }
        if failing.contains(url.absoluteString) { throw StubError() }
        guard let page = pages[url.absoluteString] ?? fallback else { throw AppleMusicNotFoundError() }
        return page
    }

    func countryCode() async throws -> String {
        countryCodeCount += 1
        guard let country else { throw StubError() }
        return country
    }
}

enum CatalogFixture {
    static func link(_ id: String, country: String = "us") -> String { "https://music.apple.com/\(country)/album/t/\(id)" }

    /// `tracks` is a page of them, as `tracks(_:next:)` makes it.
    static func album(_ id: String, title: String = "T", artistId: String? = nil, tracks: String? = nil, country: String = "us") -> String {
        let relationships = [artistId.map { #""artists":{"data":[{"id":"\#($0)"}]}"# }, tracks.map { #""tracks":\#($0)"# }]
            .compactMap(\.self).joined(separator: ",")
        return #"{"id":"\#(id)","attributes":{"name":"\#(title)","artistName":"A","url":"\#(link(id, country: country))"},"relationships":{\#(relationships)}}"#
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
