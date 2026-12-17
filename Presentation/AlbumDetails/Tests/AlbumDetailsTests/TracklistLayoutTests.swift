import Models
import Testing
@testable import AlbumDetails

@MainActor
struct TracklistLayoutTests {

    @Test func `tracks are ordered by disc then number with unnumbered ones first`() {
        let layout = TracklistLayout(tracks: [Fixture.track(2, disc: 2), Fixture.track(1, disc: nil), Fixture.track(3), Fixture.track(nil)], isExpanded: false)

        #expect(layout.sortedTracks.map(\.id) == ["1-0", "0-1", "1-3", "2-2"])
    }

    @Test(arguments: [5, 6])
    func `only lists longer than five can collapse`(count: Int) {
        let layout = TracklistLayout(tracks: (1...count).map { Fixture.track($0) }, isExpanded: false)

        #expect(layout.canCollapse == (count > 5))
        #expect(layout.visibleTracks.count == 5)
    }

    @Test func `expanded list shows every track`() {
        let layout = TracklistLayout(tracks: (1...8).map { Fixture.track($0) }, isExpanded: true)

        #expect(layout.visibleTracks.count == 8)
    }

    @Test func `disc headers appear only for multi disc albums`() {
        let single = TracklistLayout(tracks: [Fixture.track(1), Fixture.track(2, disc: nil)], isExpanded: true)
        let double = TracklistLayout(tracks: [Fixture.track(1, disc: 2), Fixture.track(1)], isExpanded: true)

        #expect(!single.showsDiscHeaders)
        #expect(single.groupedVisible.map(\.disc) == [1])
        #expect(double.showsDiscHeaders)
        #expect(double.groupedVisible.map(\.disc) == [1, 2])
    }

    @Test func `a list with room for every track never collapses`() {
        let layout = TracklistLayout(tracks: (1...12).map { Fixture.track($0) }, isExpanded: false, collapses: false)

        #expect(!layout.canCollapse)
        #expect(layout.visibleTracks.count == 12)
    }

    @Test(arguments: [(10, [5, 5]), (11, [6, 5]), (1, [1]), (2, [1, 1])])
    func `two columns split the tracks in order with the longer column first`(count: Int, lengths: [Int]) {
        let layout = TracklistLayout(tracks: (1...count).map { Fixture.track($0) }, isExpanded: false, collapses: false)

        let columns = layout.columns(2)

        #expect(columns.map { $0.flatMap(\.tracks).count } == lengths)
        #expect(columns.flatMap { $0.flatMap(\.tracks) }.map(\.id) == layout.sortedTracks.map(\.id))
    }

    @Test func `a disc that runs on into the next column is grouped there again`() {
        let tracks = (1...3).map { Fixture.track($0) } + (1...3).map { Fixture.track($0, disc: 2) }
        let layout = TracklistLayout(tracks: tracks, isExpanded: false, collapses: false)

        let columns = layout.columns(2)

        #expect(columns.map { $0.map(\.disc) } == [[1], [2]])
        let uneven = TracklistLayout(tracks: (1...4).map { Fixture.track($0) } + [Fixture.track(1, disc: 2)],
                                     isExpanded: false, collapses: false)
        #expect(uneven.columns(2).map { $0.map(\.disc) } == [[1], [1, 2]])
    }

    @Test(arguments: [0, 1])
    func `one column or none is the grouped list as it is`(count: Int) {
        let layout = TracklistLayout(tracks: (1...7).map { Fixture.track($0) }, isExpanded: false)

        let columns = layout.columns(count)

        #expect(columns.count == 1)
        #expect(columns[0].flatMap(\.tracks).map(\.id) == layout.visibleTracks.map(\.id))
    }

    @Test func `an empty tracklist is one empty column`() {
        #expect(TracklistLayout(tracks: [], isExpanded: false).columns(2).map(\.count) == [0])
    }

    @Test(arguments: [(0.0, "0:00"), (59.4, "0:59"), (59.5, "1:00"), (314.0, "5:14"), (3_725.0, "62:05")])
    func `durations read as minutes and seconds`(seconds: Double, text: String) {
        #expect(TracklistLayout.duration(seconds) == text)
    }
}
