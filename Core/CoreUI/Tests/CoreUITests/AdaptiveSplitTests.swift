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

    // A half-height sheet on an iPhone: two halves of 200 pt squeezed the sign-in prompt.
    @Test func `a narrow window wider than tall keeps the compact screen`() {
        #expect(AdaptiveSplitLayout.choose(size: CGSize(width: 440, height: 420),
                                           horizontalSizeClass: .compact, canFold: true) == .compact)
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

@MainActor
struct FoldSplitTests {

    @Test func `a window the fold doesn't cross keeps its layout`() {
        #expect(FoldSplit.around([], in: CGSize(width: 600, height: 900)) == nil)
    }

    @Test func `a fold across a tall window puts one half above it and one below`() {
        let fold = CGRect(x: -40, y: 430, width: 700, height: 40)

        let split = FoldSplit.around([fold], in: CGSize(width: 600, height: 900))

        #expect(split == FoldSplit(arrangement: .stacked, first: 430, gap: 40, second: 430))
    }

    @Test func `a fold from top to bottom puts the halves side by side around it`() {
        let fold = CGRect(x: 430, y: -20, width: 40, height: 640)

        let split = FoldSplit.around([fold], in: CGSize(width: 900, height: 600))

        #expect(split == FoldSplit(arrangement: .sideBySide, first: 430, gap: 40, second: 430))
    }

    @Test(arguments: [
        CGRect(x: 0, y: 380, width: 600, height: 40),
        CGRect(x: 0, y: -30, width: 600, height: 40),
        CGRect(x: 0, y: 20, width: 600, height: 40)
    ])
    func `a fold at or near the window's edge splits nothing`(fold: CGRect) {
        #expect(FoldSplit.around([fold], in: CGSize(width: 600, height: 400)) == nil)
    }

    @Test func `the first fold that crosses the window decides the split`() {
        let atEdge = CGRect(x: 0, y: -30, width: 600, height: 40)
        let across = CGRect(x: 0, y: 200, width: 600, height: 40)

        let split = FoldSplit.around([atEdge, across], in: CGSize(width: 600, height: 500))

        #expect(split == FoldSplit(arrangement: .stacked, first: 200, gap: 40, second: 260))
    }
}
