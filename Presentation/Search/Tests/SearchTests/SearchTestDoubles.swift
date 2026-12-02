import Analytics
import Foundation
import Models
import SearchUse
@testable import Search

struct StubError: Error {}

/// Records every analytics call instead of sending it to Firebase.
@MainActor
final class StubAnalyticsBackend: AnalyticsBackend {
    private(set) var events: [(name: String, parameters: [String: Any]?)] = []

    func logEvent(_ name: String, parameters: [String: Any]?) {
        events.append((name, parameters))
    }

    func setConsent(analyticsGranted: Bool) {}
    func setCollectionEnabled(_ enabled: Bool) {}
    func resetData() {}
    func setUserProperty(_ value: String?, forName name: String) {}
    func setUserID(_ userId: String?) {}

    /// Whether `event` was logged with exactly its name and parameters.
    func logged(_ event: AnalyticsEvent) -> Bool {
        let expected = event.parameters as NSDictionary
        return events.contains { $0.name == event.name && (($0.parameters ?? [:]) as NSDictionary) == expected }
    }
}

/// An opted-in analytics manager over its own defaults suite, recording into a stub.
@MainActor
func makeAnalytics() -> (AnalyticsManager, StubAnalyticsBackend) {
    let backend = StubAnalyticsBackend()
    let manager = AnalyticsManager(defaults: UserDefaults(suiteName: "Analytics.\(UUID())")!, backend: backend)
    manager.setAnalyticsEnabled(true)
    return (manager, backend)
}

/// One stub for the four search use cases. Main-actor because the protocols
/// inherit their package's default main-actor isolation.
@MainActor
final class StubSearchUseCases: GetSearchUseCaseProtocol, GetRecentAlbumsUseCaseProtocol, SaveRecentAlbumUseCaseProtocol, ClearRecentAlbumsUseCaseProtocol {
    var results: [String: MusicSearchResults] = [:]
    var failingTerms: Set<String> = []
    /// How long each call takes, in call order. Like a network request, a call runs to its end
    /// and only then throws if it was cancelled meanwhile.
    var delays: [Duration] = []
    var recents: [AppleMusicAlbumData] = []
    private(set) var searchedTerms: [String] = []

    func search(searchTerm: String) async throws -> MusicSearchResults {
        searchedTerms.append(searchTerm)
        if searchedTerms.count <= delays.count {
            let delay = delays[searchedTerms.count - 1]
            await Task.detached { try? await Task.sleep(for: delay) }.value   // a cancel does not stop the wire
            try Task.checkCancellation()
        }
        if failingTerms.contains(searchTerm) { throw StubError() }
        return results[searchTerm] ?? .empty
    }

    func fetchRecentAlbums() async -> [AppleMusicAlbumData] { recents }
    func save(album: AppleMusicAlbumData) async { recents.insert(album, at: 0) }
    func clearAll() async { recents = [] }
}

/// What the search screen asked for, in order.
final class SearchRequests {
    var albums: [String] = []
    var artists: [String] = []
    var alerts = 0
}

extension SearchViewModel {
    /// Waits for the effects in flight, including ones they start in turn.
    func settled() async {
        var awaited: Task<Void, Never>?
        while let effect = pending, effect != awaited {
            awaited = effect
            await effect.value
        }
    }
}
