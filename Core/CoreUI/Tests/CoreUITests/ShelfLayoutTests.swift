import CoreGraphics
import Testing
@testable import CoreUI

@MainActor
struct ShelfLayoutTests {

    @Test(arguments: [(CGFloat(700), 4), (CGFloat(900), 5), (CGFloat(1200), 7)])
    func `a wider shelf fits more whole columns`(width: CGFloat, columns: Int) {
        #expect(ShelfLayout.fitting(width: width).columns == columns)
    }

    @Test(arguments: [CGFloat(700), 900, 1200])
    func `columns and the peek fill the shelf exactly`(width: CGFloat) {
        let layout = ShelfLayout.fitting(width: width)
        let used = Spacing.lg + CGFloat(layout.columns) * (layout.itemWidth + Spacing.sm) + Size.shelfPeek

        #expect(abs(used - width) < 0.001)
    }

    @Test(arguments: [CGFloat(0), 100, 700, 1200])
    func `a cover is never narrower than the minimum`(width: CGFloat) {
        #expect(ShelfLayout.fitting(width: width).itemWidth >= Size.shelfItemMin)
    }

    @Test func `a shelf too narrow for one column still shows one`() {
        #expect(ShelfLayout.fitting(width: 0).columns == 1)
    }
}

@MainActor
struct MeshBackgroundTests {

    @Test func `the window the halos were tuned on keeps them as they are`() {
        #expect(MeshBackground.scale(for: Halo.meshReference) == 1)
    }

    @Test func `a smaller window never shrinks the halos`() {
        #expect(MeshBackground.scale(for: CGSize(width: 320, height: 600)) == 1)
    }

    @Test(arguments: [
        (CGSize(width: 804, height: 874), CGFloat(2)),
        (CGSize(width: 402, height: 1311), CGFloat(1.5)),
        (CGSize(width: 1206, height: 1311), CGFloat(3))
    ])
    func `a larger window grows the halos by its larger stretch`(size: CGSize, scale: CGFloat) {
        #expect(abs(MeshBackground.scale(for: size) - scale) < 0.001)
    }
}
