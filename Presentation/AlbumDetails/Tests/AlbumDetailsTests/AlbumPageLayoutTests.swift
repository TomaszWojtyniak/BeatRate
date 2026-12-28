import CoreGraphics
import Testing
@testable import AlbumDetails

@MainActor
struct AlbumPageLayoutTests {

    @Test func `an iPhone in portrait is one column under an edge to edge sleeve`() {
        let layout = AlbumPageLayout(size: CGSize(width: 402, height: 780))

        #expect(!layout.isWide && !layout.isLow && layout.bleeds)
    }

    @Test func `a bar standing beside the page keeps the sleeve inside its margins`() {
        let layout = AlbumPageLayout(size: CGSize(width: 400, height: 900), sideBar: 66)

        #expect(!layout.bleeds)
        #expect(layout.cover == 360)
    }

    @Test func `an iPhone on its side puts a small sleeve beside the title, the tracks next to both`() {
        let layout = AlbumPageLayout(size: CGSize(width: 620, height: 380), isShort: true)

        #expect(layout.isWide && layout.isLow && !layout.bleeds)
    }

    @Test func `a large window caps the sleeve's column and leaves room for the rating`() {
        let layout = AlbumPageLayout(size: CGSize(width: 1300, height: 900))

        #expect(layout.isWide && !layout.isLow)
        #expect(layout.column == AlbumPageLayout.columnMax)
        #expect(layout.cover == 440)
    }

    @Test func `the columns split the whole screen, bars included`() {
        #expect(AlbumPageLayout(size: CGSize(width: 900, height: 700), sideBar: 60).column == 480)
    }

    @Test(arguments: [(true, true), (false, false)])
    func `a fold across a tall window leaves each part half its height`(hasFold: Bool, isLow: Bool) {
        #expect(AlbumPageLayout(size: CGSize(width: 740, height: 1000), hasFold: hasFold).isLow == isLow)
    }

    @Test func `a page not measured yet still has a cover`() {
        #expect(AlbumPageLayout(size: .zero).cover == AlbumPageLayout.coverMin)
    }
}
