import Analytics
import IntrospectionKit
import Models
import SearchUse
import Testing
@testable import Account

struct FavoritesManagerViewModelTests {
    private let search = StubSearchUseCase()
    private let analytics: AnalyticsManager
    private let backend: StubAnalyticsBackend
    private let outcome = SheetOutcome<[AlbumModel]>()

    init() {
        (analytics, backend) = makeAnalytics()
    }

    private func viewModel(_ initial: [AlbumModel] = []) -> FavoritesManagerViewModel {
        FavoritesManagerViewModel(initial: initial, search: search, analytics: analytics, debounce: .zero,
                                  onSave: { [outcome] in outcome.saved.append($0) }, close: { [outcome] in outcome.closes += 1 })
    }

    /// A manager whose search for "q" found `ids`.
    private func searched(_ ids: [String], initial: [AlbumModel] = []) async -> FavoritesManagerViewModel {
        search.results["q"] = MusicSearchResults(albums: ids.map(Fixture.appleMusic), artists: [])
        let viewModel = viewModel(initial)
        viewModel.send(action: .query("q"))
        await viewModel.settled()
        return viewModel
    }

    @Test func `a found album is added once and logged`() async {
        let viewModel = await searched(["a"])

        viewModel.send(action: .add(id: "a"))
        viewModel.send(action: .add(id: "a"))

        #expect(viewModel.state.working.map(\.id) == ["a"])
        #expect(backend.events.filter { $0.name == AnalyticsEvent.favoriteAdded(albumId: "a").name }.count == 1)
    }

    @Test func `favorites stop at four`() async {
        let viewModel = await searched(["e"], initial: ["a", "b", "c", "d"].map { Fixture.album($0) })

        #expect(viewModel.state.canAddMore == false)
        viewModel.send(action: .add(id: "e"))

        #expect(viewModel.state.working.map(\.id) == ["a", "b", "c", "d"])
    }

    @Test func `an album that was not found is not added`() {
        let viewModel = viewModel()

        viewModel.send(action: .add(id: "x"))

        #expect(viewModel.state.working.isEmpty)
    }

    @Test(arguments: [(0, 3, ["b", "c", "a"]), (2, 0, ["c", "a", "b"]), (1, 1, ["a", "b", "c"]), (5, 0, ["a", "b", "c"])])
    func `a favorite moves to where it was dropped`(from: Int, to: Int, order: [String]) {
        let viewModel = viewModel(["a", "b", "c"].map { Fixture.album($0) })

        viewModel.send(action: .move(from: from, to: to))

        #expect(viewModel.state.working.map(\.id) == order)
    }

    @Test func `a removed favorite is logged and an index past the end is ignored`() {
        let viewModel = viewModel(["a", "b"].map { Fixture.album($0) })

        viewModel.send(action: .remove(at: 0))
        viewModel.send(action: .remove(at: 5))

        #expect(viewModel.state.working.map(\.id) == ["b"])
        #expect(backend.logged(.favoriteRemoved))
    }

    @Test func `search trims the text and lists the albums found`() async {
        let viewModel = viewModel()
        search.results["daft"] = MusicSearchResults(albums: [Fixture.appleMusic("a")], artists: [])

        viewModel.send(action: .query("  daft "))
        #expect(viewModel.state.isSearching)
        await viewModel.settled()

        #expect(search.searchedTerms == ["daft"])
        #expect(viewModel.state.results.map(\.id) == ["a"])
        #expect(viewModel.state.isSearching == false)
        #expect(viewModel.state.query == "  daft ")
    }

    @Test func `a newer query drops the answer to the older one`() async {
        let viewModel = viewModel()
        search.results["new"] = MusicSearchResults(albums: [Fixture.appleMusic("n")], artists: [])

        viewModel.send(action: .query("old"))
        viewModel.send(message: .results(term: "old", [Fixture.appleMusic("o")]))
        viewModel.send(action: .query("new"))
        viewModel.send(message: .results(term: "old", [Fixture.appleMusic("o")]))
        await viewModel.settled()

        #expect(search.searchedTerms == ["new"])
        #expect(viewModel.state.results.map(\.id) == ["n"])
    }

    @Test func `a blank query clears the results at once`() async {
        let viewModel = await searched(["a"])

        viewModel.send(action: .query(" "))

        #expect(viewModel.state.results.isEmpty)
        #expect(viewModel.state.isSearching == false)
    }

    @Test func `a failed search shows no results`() async {
        let viewModel = await searched(["a"])
        search.failingTerms = ["bad"]

        viewModel.send(action: .query("bad"))
        await viewModel.settled()

        #expect(viewModel.state.results.isEmpty)
        #expect(viewModel.state.isSearching == false)
    }

    @Test func `save hands the favorites over, logs and closes`() async {
        let viewModel = await searched(["a"])
        viewModel.send(action: .add(id: "a"))

        viewModel.send(action: .save)
        await viewModel.settled()

        #expect(outcome.saved.map { $0.map(\.id) } == [["a"]])
        #expect(outcome.closes == 1)
        #expect(backend.logged(.favoritesSaved(count: 1)))
    }

    @Test func `cancel closes without saving`() async {
        let viewModel = viewModel([Fixture.album("a")])

        viewModel.send(action: .cancel)
        await viewModel.settled()

        #expect(outcome.saved.isEmpty)
        #expect(outcome.closes == 1)
    }

    @Test func `the node lists every action and they reach the view model`() async {
        search.results["q"] = MusicSearchResults(albums: [Fixture.appleMusic("a"), Fixture.appleMusic("b")], artists: [])
        let viewModel = viewModel()
        let node = IntrospectionSession(root: viewModel)

        #expect(node.handle("ls").hasPrefix("FavoritesManager\n"))
        #expect(node.handle("ls").hasSuffix("actions Query {text}, Add {id}, Remove {index}, Move {from, to}, Save, Cancel"))
        #expect(node.handle(#"do Query {"text":"q"}"#) == "ok")
        await viewModel.settled()
        #expect(node.handle(#"do Add {"id":"a"}"#) == "ok")
        #expect(node.handle(#"do Add {"id":"b"}"#) == "ok")
        #expect(node.handle(#"do Move {"from":1,"to":0}"#) == "ok")
        #expect(node.handle(#"do Remove {"index":1}"#) == "ok")
        #expect(viewModel.state.working.map(\.id) == ["b"])
        #expect(node.handle("do Cancel") == "ok")
        #expect(node.handle("do Save") == "ok")
        await viewModel.settled()

        #expect(outcome.closes == 2)
        #expect(outcome.saved.count == 1)
    }
}
