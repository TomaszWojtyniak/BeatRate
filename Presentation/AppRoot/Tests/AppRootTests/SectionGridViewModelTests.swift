import Analytics
import IntrospectionKit
import Models
import Testing
@testable import AppRoot

struct SectionGridViewModelTests {
    private let harness = Harness(consent: true)
    private let opened = Destinations()
    private static let album = AlbumModel(id: "7", appleMusicAlbumData: AppleMusicAlbumData(
        id: "7", title: "T", artist: "A", coverUrl: nil, releaseDate: nil, genre: nil), firebaseAlbumData: nil)

    private func grid() -> SectionGridViewModel {
        SectionGridViewModel(title: .named(name: "Nowości"), analyticsName: "New Releases", albums: [Self.album],
                             source: .account, analytics: harness.analytics) { [opened] in opened.all.append($0) }
    }

    @Test func `an album tapped in the grid logs the grid as its source and opens it`() async {
        let grid = grid()

        grid.send(action: .openAlbum(id: "7"))
        await grid.settled()

        #expect(opened.all == [.album(Self.album)])
        #expect(harness.backend.events == [AnalyticsEvent.albumTap(source: .sectionGrid, albumId: "7", section: "New Releases").name])
    }

    @Test func `an album not in the grid is ignored`() async {
        let grid = grid()

        grid.send(action: .openAlbum(id: "nope"))
        await grid.settled()

        #expect(opened.all.isEmpty)
        #expect(harness.backend.events.isEmpty)
    }

    @Test func `the grid's screen view keeps its section and source`() {
        let parameters = Route.sectionGrid(grid()).screenView.parameters as? [String: String]

        #expect(parameters == ["screen_name": "section_grid", "screen_class": "section_grid",
                               "section": "New Releases", "source": "account"])
    }

    @Test func `the node shows the grid and opens an album from it`() async {
        let grid = grid()
        let session = IntrospectionSession(root: grid)

        #expect(session.handle("ls").hasPrefix("SectionGrid\n"))
        #expect(session.handle("ls").hasSuffix("actions OpenAlbum {id}"))
        #expect(session.handle(#"do OpenAlbum {"id":"7"}"#) == "ok")
        await grid.settled()

        #expect(opened.all.count == 1)
    }
}

/// Where a screen asked to go, in order.
final class Destinations {
    var all: [Destination] = []
}

extension SectionGridViewModel {
    func settled() async { await pending?.value }
}
