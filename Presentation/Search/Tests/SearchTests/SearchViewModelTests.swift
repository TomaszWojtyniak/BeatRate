import Analytics
import Foundation
import IntrospectionKit
import Models
import Testing
@testable import Search

struct SearchViewModelTests {
    private let useCases = StubSearchUseCases()
    private let analytics: AnalyticsManager
    private let backend: StubAnalyticsBackend
    private let requests = SearchRequests()

    private static func album(_ id: String) -> AppleMusicAlbumData {
        AppleMusicAlbumData(id: id, title: "Album \(id)", artist: "Artist", coverUrl: nil, releaseDate: nil, genre: nil)
    }

    private static let artist = AppleMusicArtistData(id: "ar", name: "Drake", imageUrl: nil, genres: [], appleMusicUrl: nil)

    init() {
        (analytics, backend) = makeAnalytics()
    }

    private func searches(_ count: Int) async {
        while useCases.searchedTerms.count < count { try? await Task.sleep(for: .milliseconds(1)) }
    }

    private func viewModel(debounce: Duration = .zero) -> SearchViewModel {
        SearchViewModel(search: useCases, recents: useCases, saveRecent: useCases, clearRecents: useCases,
                        analytics: analytics, debounce: debounce,
                        openAlbum: { [requests] in requests.albums.append($0) },
                        openArtist: { [requests] in requests.artists.append($0) },
                        askToClearRecents: { [requests] in requests.alerts += 1 })
    }

    private func searched(_ term: String = "drake") async -> SearchViewModel {
        useCases.results[term] = MusicSearchResults(albums: [Self.album("a1")], artists: [Self.artist])
        let viewModel = viewModel()
        viewModel.send(action: .query(term))
        await viewModel.settled()
        return viewModel
    }

    // MARK: Searching

    @Test func `a query waits before searching`() async {
        let viewModel = viewModel(debounce: .seconds(10))

        viewModel.send(action: .query("drake"))
        await Task.yield()

        #expect(viewModel.state.isSearching)
        #expect(useCases.searchedTerms.isEmpty)
    }

    // Typing "a", "ab", back to "a": the first search is cancelled and must not report an
    // empty answer for the "a" now on screen.
    @Test func `a cancelled search never reports an empty answer`() async {
        useCases.results["a"] = MusicSearchResults(albums: [Self.album("a1")], artists: [])
        useCases.delays = [.milliseconds(100), .milliseconds(10), .seconds(1)]
        let viewModel = viewModel()

        // Each search must reach the stub before the next keystroke: the delays go by call
        // order, and a search cancelled before it starts would shift them (flaky on CI).
        viewModel.send(action: .query("a"))
        await searches(1)
        viewModel.send(action: .query("ab"))
        await searches(2)
        viewModel.send(action: .query("a"))
        await searches(3)
        try? await Task.sleep(for: .milliseconds(150))   // the first, stale answer is back

        #expect(viewModel.state.isSearching)
        await viewModel.settled()
        #expect(viewModel.state.albums.map(\.id) == ["a1"])
    }

    @Test func `the same query or scope again changes nothing`() async {
        let viewModel = await searched()

        viewModel.send(action: .query("drake"))
        viewModel.send(action: .scope(.albums))
        await viewModel.settled()

        #expect(useCases.searchedTerms == ["drake"])
        #expect(!viewModel.state.isSearching)
        #expect(!backend.events.contains { $0.name == "search_scope_changed" })
    }

    @Test func `typing again cancels the search in flight`() async {
        let viewModel = viewModel(debounce: .milliseconds(100))

        viewModel.send(action: .query("dr"))
        viewModel.send(action: .query("drake"))
        await viewModel.settled()

        #expect(useCases.searchedTerms == ["drake"])
    }

    @Test func `an answer for an older query is dropped`() async {
        let viewModel = viewModel()
        var state = viewModel.state
        state.query = "drake"

        viewModel.update(state: &state, message: .results(query: "dr", MusicSearchResults(albums: [Self.album("old")], artists: [])))

        #expect(state.albums.isEmpty)
        viewModel.update(state: &state, message: .results(query: "drake", MusicSearchResults(albums: [Self.album("new")], artists: [])))
        #expect(state.albums.map(\.id) == ["new"])
        #expect(!state.isSearching)
    }

    @Test func `an empty query clears the results without searching`() async {
        let viewModel = await searched()

        viewModel.send(action: .query(""))

        #expect(viewModel.state.albums.isEmpty)
        #expect(viewModel.state.artists.isEmpty)
        #expect(!viewModel.state.isSearching)
        #expect(useCases.searchedTerms == ["drake"])
    }

    @Test func `a failed search shows no results`() async {
        useCases.failingTerms = ["drake"]
        let viewModel = viewModel()

        viewModel.send(action: .query("drake"))
        await viewModel.settled()

        #expect(viewModel.state.albums.isEmpty)
        #expect(!viewModel.state.isSearching)
    }

    @Test func `results are logged with their counts`() async {
        _ = await searched()

        #expect(backend.logged(.search(albumCount: 1, artistCount: 1)))
    }

    @Test func `a scope change is logged`() async {
        let viewModel = viewModel()

        viewModel.send(action: .scope(.artists))

        #expect(viewModel.state.scope == .artists)
        #expect(backend.logged(.searchScopeChanged(scope: "artists")))
    }

    // MARK: Opening

    @Test func `opening an album saves it to recents and puts it on top`() async {
        useCases.recents = [Self.album("r1")]
        let viewModel = await searched()

        viewModel.send(action: .openAlbum(id: "a1", source: .searchResult))
        await viewModel.settled()

        #expect(requests.albums == ["a1"])
        #expect(viewModel.state.recents.map(\.id) == ["a1", "r1"])
        #expect(backend.logged(.albumTap(source: .searchResult, albumId: "a1")))
    }

    @Test func `a recent album opens from the recents`() async {
        useCases.recents = [Self.album("r1")]
        let viewModel = viewModel()
        viewModel.focused()
        await viewModel.settled()

        viewModel.send(action: .openAlbum(id: "r1", source: .searchRecent))
        await viewModel.settled()

        #expect(requests.albums == ["r1"])
        #expect(backend.logged(.albumTap(source: .searchRecent, albumId: "r1")))
    }

    @Test func `opening an artist logs it and opens it`() async {
        let viewModel = await searched()

        viewModel.send(action: .openArtist(id: "ar"))
        await viewModel.settled()

        #expect(requests.artists == ["ar"])
        #expect(backend.logged(.artistTap(artistId: "ar")))
    }

    @Test(arguments: [SearchViewModel.Action.openAlbum(id: "nope", source: .searchResult), .openArtist(id: "nope")])
    func `unknown albums and artists are ignored`(action: SearchViewModel.Action) async {
        let viewModel = await searched()

        viewModel.send(action: action)
        await viewModel.settled()

        #expect(requests.albums.isEmpty)
        #expect(requests.artists.isEmpty)
    }

    // MARK: Recents

    @Test func `recents load on every focus`() async {
        let viewModel = viewModel()
        viewModel.focused()
        await viewModel.settled()
        #expect(viewModel.state.recents.isEmpty)

        useCases.recents = [Self.album("r1")]
        viewModel.focused()
        await viewModel.settled()

        #expect(viewModel.state.recents.map(\.id) == ["r1"])
    }

    @Test func `asking to clear recents raises the alert and changes nothing yet`() async {
        useCases.recents = [Self.album("r1")]
        let viewModel = viewModel()
        viewModel.focused()
        await viewModel.settled()

        viewModel.send(action: .askToClearRecents)
        await viewModel.settled()

        #expect(requests.alerts == 1)
        #expect(viewModel.state.recents.count == 1)
    }

    @Test func `asking to clear no recents raises no alert`() async {
        let viewModel = viewModel()

        viewModel.send(action: .askToClearRecents)
        await viewModel.settled()

        #expect(requests.alerts == 0)
    }

    @Test func `clearing recents logs the confirmation and empties them`() async {
        useCases.recents = [Self.album("r1")]
        let viewModel = viewModel()
        viewModel.focused()
        await viewModel.settled()

        viewModel.clearRecentsConfirmed()
        await viewModel.settled()

        #expect(viewModel.state.recents.isEmpty)
        #expect(useCases.recents.isEmpty)
        #expect(backend.logged(.recentClearConfirm))
    }

    // MARK: Node

    @Test func `the node lists every action and they reach the view model`() async {
        let viewModel = await searched()
        let session = IntrospectionSession(root: viewModel)

        #expect(session.handle("ls").hasPrefix("Search\n"))
        #expect(session.handle("ls").hasSuffix("actions Query {text}, Scope {scope}, OpenAlbum {id}, OpenArtist {id}, ClearRecents"))
        #expect(session.handle(#"do Scope {"scope":"artists"}"#) == "ok")
        #expect(session.handle(#"do OpenAlbum {"id":"a1"}"#) == "ok")
        await viewModel.settled()
        #expect(session.handle(#"do OpenArtist {"id":"ar"}"#) == "ok")
        #expect(session.handle("do ClearRecents") == "ok")
        #expect(session.handle(#"do Query {"text":""}"#) == "ok")
        #expect(session.handle(#"do OpenAlbum {"id":"a1"}"#) == "ok")
        await viewModel.settled()

        #expect(viewModel.state.scope == .artists)
        #expect(requests.albums == ["a1", "a1"])
        #expect(requests.artists == ["ar"])
        #expect(requests.alerts == 1)
        #expect(backend.logged(.albumTap(source: .searchRecent, albumId: "a1")))
    }
}
