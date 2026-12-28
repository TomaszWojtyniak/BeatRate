import SwiftUI
import Testing
import UIKit
@testable import CoreUI

@MainActor
struct ColorPaletteTests {

    @Test(arguments: [ColorScheme.light, .dark])
    func `ink reads on the page background`(scheme: ColorScheme) {
        let page = Color(uiColor: .systemBackground).resolved(in: scheme)

        #expect(Color.ink.resolved(in: scheme).contrast(with: page) >= 4.5)
        #expect(Color.errorRed.resolved(in: scheme).contrast(with: page) >= 4.5)
    }

    @Test(arguments: [ColorScheme.light, .dark])
    func `white reads on every fill it is put on`(scheme: ColorScheme) {
        for fill in [Color.inkFill, .brand, .ratingBadge, .sleeveDefault] {
            #expect(Color.white.resolved().contrast(with: fill.resolved(in: scheme)) >= 4.5)
        }
    }

    @Test func `ink is the brand blue in light mode and lighter in dark mode`() {
        #expect(Color.ink.resolved(in: .light) == Color.brand.resolved())
        #expect(Color.ink.resolved(in: .dark) != Color.brand.resolved())
    }

    // The renderer resolves dynamic colours off the main thread; one bound to the main
    // actor stops the app there.
    @Test func `an adaptive colour resolves off the main actor`() async {
        let ink = UIColor(Color.ink)
        let resolved = await Task.detached {
            ink.resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark))
        }.value

        #expect(resolved != ink.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light)))
    }

    @Test func `hex reads as red, green and blue`() {
        #expect(Color(hex: 0xFF8000).resolved() == Color(.sRGB, red: 1, green: 128 / 255, blue: 0).resolved())
    }
}
