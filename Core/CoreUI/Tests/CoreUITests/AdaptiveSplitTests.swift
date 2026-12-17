import CoreGraphics
import SwiftUI
import Testing
@testable import CoreUI

@MainActor
struct AdaptiveSplitLayoutTests {

    @Test func `a portrait iPhone keeps the compact screen`() {
        let layout = AdaptiveSplitLayout.choose(size: CGSize(width: 402, height: 874),
                                                horizontalSizeClass: .compact, canFold: true)
        #expect(layout == .compact)
    }

    @Test func `a window not measured yet keeps the compact screen`() {
        #expect(AdaptiveSplitLayout.choose(size: .zero, horizontalSizeClass: .compact, canFold: true) == .compact)
    }

    @Test(arguments: [CGSize(width: 874, height: 402), CGSize(width: 1000, height: 466)])
    func `a compact window wider than tall puts the halves side by side`(size: CGSize) {
        #expect(AdaptiveSplitLayout.choose(size: size, horizontalSizeClass: .compact, canFold: true) == .sideBySide)
    }

    @Test func `a compact window as wide as the split minimum shows the halves as one centred block`() {
        let layout = AdaptiveSplitLayout.choose(size: CGSize(width: Size.splitMinWidth, height: 900),
                                                horizontalSizeClass: .compact, canFold: true)
        #expect(layout == .centred)
    }

    @Test(arguments: [CGSize(width: 1000, height: 740), CGSize(width: 740, height: 1000)])
    func `a regular window splits at the fold whatever its shape`(size: CGSize) {
        #expect(AdaptiveSplitLayout.choose(size: size, horizontalSizeClass: .regular, canFold: true) == .fold)
    }

    @Test(arguments: [
        (CGSize(width: 1000, height: 740), AdaptiveSplitLayout.sideBySide),
        (CGSize(width: 740, height: 1000), AdaptiveSplitLayout.centred)
    ])
    func `a regular window that cannot fold splits by its shape`(size: CGSize, layout: AdaptiveSplitLayout) {
        #expect(AdaptiveSplitLayout.choose(size: size, horizontalSizeClass: .regular, canFold: false) == layout)
    }
}

@MainActor
struct PaneSafeAreaTests {

    /// A 1000 × 800 screen with a 60 pt status bar, a 40 pt home indicator and a
    /// 100 pt vertical tab bar at the trailing edge.
    static let safeFrame = CGRect(x: 0, y: 60, width: 900, height: 700)

    @Test func `a half inside the safe area needs no inset`() {
        let insets = PaneSafeArea.insets(pane: CGRect(x: 100, y: 100, width: 300, height: 300),
                                         safeFrame: Self.safeFrame)
        #expect(insets == EdgeInsets())
    }

    @Test func `the leading half gets back the bars it overlaps above and below`() {
        let insets = PaneSafeArea.insets(pane: CGRect(x: 0, y: 0, width: 500, height: 800),
                                         safeFrame: Self.safeFrame)
        #expect(insets == EdgeInsets(top: 60, leading: 0, bottom: 40, trailing: 0))
    }

    @Test func `the trailing half also gets back the vertical tab bar it overlaps`() {
        let insets = PaneSafeArea.insets(pane: CGRect(x: 500, y: 0, width: 500, height: 800),
                                         safeFrame: Self.safeFrame)
        #expect(insets == EdgeInsets(top: 60, leading: 0, bottom: 40, trailing: 100))
    }

    @Test(arguments: [
        (CGRect.zero, CGRect(x: 0, y: 60, width: 900, height: 700)),
        (CGRect(x: 0, y: 0, width: 500, height: 800), CGRect.zero)
    ])
    func `nothing is inset before both frames are measured`(pane: CGRect, safeFrame: CGRect) {
        #expect(PaneSafeArea.insets(pane: pane, safeFrame: safeFrame) == EdgeInsets())
    }
}
