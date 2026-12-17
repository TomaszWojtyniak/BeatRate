import CoreGraphics
import Testing
@testable import CoreUI

@MainActor
struct CoverSizeTests {

    @Test func `before the column is measured the covers take their usual sizes`() {
        #expect(CoverSize.hero(inColumn: 0) == Size.coverHero)
        #expect(CoverSize.besideTitle(inColumn: 0) == Size.thumbnailLarge)
    }

    @Test func `a hero cover keeps its size in a roomy column`() {
        #expect(CoverSize.hero(inColumn: 600) == Size.coverHero)
    }

    @Test func `a hero cover never runs past a narrow column's padding`() {
        #expect(CoverSize.hero(inColumn: 250) == 250 - Spacing.lg * 2)
    }

    @Test func `a roomy column can take the larger hero cover`() {
        #expect(CoverSize.hero(inColumn: 688, largest: Size.coverHeroLarge) == Size.coverHeroLarge)
        #expect(CoverSize.hero(inColumn: 0, largest: Size.coverHeroLarge) == Size.coverHeroLarge)
    }

    @Test func `the larger hero cover still fits a column narrower than it`() {
        #expect(CoverSize.hero(inColumn: 360, largest: Size.coverHeroLarge) == 360 - Spacing.lg * 2)
    }

    @Test func `a cover beside the title is at most a large thumbnail`() {
        #expect(CoverSize.besideTitle(inColumn: 874) == Size.thumbnailLarge)
    }

    @Test func `a cover beside the title leaves the title the other half of a narrow column`() {
        let width: CGFloat = 300
        let cover = CoverSize.besideTitle(inColumn: width)
        let title = width - Spacing.lg * 2 - Spacing.md - cover

        #expect(cover < Size.thumbnailLarge)
        #expect(abs(title - cover) < 0.001)
    }

    @Test func `a column narrower than its padding leaves no cover rather than a negative one`() {
        #expect(CoverSize.hero(inColumn: 30) == 0)
        #expect(CoverSize.besideTitle(inColumn: 30) == 0)
    }
}

@MainActor
struct FitScaleTests {

    @Test func `content that fits keeps its size`() {
        #expect(FitScale.toFit(natural: 300, available: 400) == 1)
    }

    @Test func `content wider than its space shrinks to fit it exactly`() {
        #expect(FitScale.toFit(natural: 400, available: 300) == 0.75)
    }

    @Test(arguments: [(CGFloat(0), CGFloat(300)), (CGFloat(400), CGFloat(0))])
    func `nothing shrinks before both widths are measured`(natural: CGFloat, available: CGFloat) {
        #expect(FitScale.toFit(natural: natural, available: available) == 1)
    }
}
