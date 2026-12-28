import Foundation
import SwiftUI
import Testing
import UIKit
@testable import CoreUI

@MainActor
struct SleeveColorTests {
    private static let darkRed = UIColor(red: 0.4, green: 0, blue: 0, alpha: 1)
    private static let grey = UIColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 1)

    @Test func `the most colourful quadrant gives the sleeve its colour`() throws {
        let data = ArtworkFixture.quadrants([Self.grey, Self.grey, Self.darkRed, Self.grey])

        let sleeve = try #require(SleeveColor.extract(fromImageData: data))

        #expect(sleeve.resolved() == Color(Self.darkRed).resolved())
    }

    // Saturation alone would pick it: near-black red is fully saturated.
    @Test func `a nearly black quadrant does not pass for a colour`() throws {
        let nearlyBlack = UIColor(red: 0.02, green: 0, blue: 0, alpha: 1)
        let data = ArtworkFixture.quadrants([nearlyBlack, Self.darkRed, nearlyBlack, nearlyBlack])

        let sleeve = try #require(SleeveColor.extract(fromImageData: data))

        #expect(sleeve.resolved() == Color(Self.darkRed).resolved())
    }

    @Test(arguments: [UIColor.white, .yellow, .cyan, .orange, .systemPink, .gray, .black])
    func `white text reads on the sleeve of any cover`(cover: UIColor) throws {
        let sleeve = try #require(SleeveColor.extract(fromImageData: ArtworkFixture.flat(cover))).resolved()
        let secondary = Color.onSleeveSecondary.resolved().over(sleeve)

        #expect(Color.white.resolved().contrast(with: sleeve) >= 6.9)
        #expect(secondary.contrast(with: sleeve) >= 4.5)
    }

    @Test func `darkening keeps the hue`() {
        let sleeve = SleeveColor.darkened((r: 1, g: 0.5, b: 0))

        #expect(sleeve.r > sleeve.g && sleeve.g > sleeve.b)
        #expect(sleeve.b == 0)
    }

    @Test func `a dark colour stays as it is`() {
        #expect(SleeveColor.darkened((r: 0.2, g: 0.1, b: 0.1)) == (r: 0.2, g: 0.1, b: 0.1))
    }

    @Test func `a single pixel or bytes that are not an image give no colour`() {
        #expect(SleeveColor.extract(fromImageData: ArtworkFixture.flat(Self.darkRed, side: 1)) == nil)
        #expect(SleeveColor.extract(fromImageData: Data("not an image".utf8)) == nil)
    }

    @Test func `the cover is downloaded from its url`() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).png")
        try ArtworkFixture.flat(Self.darkRed).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        #expect(await SleeveColor.extract(from: url)?.resolved() == Color(Self.darkRed).resolved())
    }

    @Test func `an unreachable url gives no colour`() async {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).png")

        #expect(await SleeveColor.extract(from: url) == nil)
    }
}
