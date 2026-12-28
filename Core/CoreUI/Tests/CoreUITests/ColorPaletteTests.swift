import SwiftUI
import Testing
@testable import CoreUI

@MainActor
struct ColorPaletteTests {

    @Test(arguments: await [
        Color.backgroundColor, .primaryText, .secondaryText, .accentSecondary,
        .accentSecondarySoft, .accentSecondaryTint, .errorRed, .surfaceStroke,
        .accentPrimaryText,
    ])
    func `adaptive colour changes between light and dark mode`(color: Color) {
        #expect(color.resolved(in: .light) != color.resolved(in: .dark))
    }

    @Test func `brand honey is E6B655 in both modes`() {
        let honey = Color(hex: "E6B655")

        #expect(Color.accentPrimary.resolved(in: .light) == honey.resolved())
        #expect(Color.accentPrimary.resolved(in: .dark) == honey.resolved())
    }

    @Test(arguments: await [
        (Color.primaryTextOnDark, Color.primaryText),
        (.secondaryTextOnDark, .secondaryText),
    ])
    func `fixed on dark text matches the adaptive text in dark mode`(fixed: Color, adaptive: Color) {
        #expect(fixed.resolved(in: .light) == adaptive.resolved(in: .dark))
    }

    @Test func `honey text is the brand honey in dark mode`() {
        #expect(Color.accentPrimaryText.resolved(in: .dark) == Color.accentPrimary.resolved(in: .dark))
    }

    @Test(arguments: [ColorScheme.light, .dark])
    func `honey text reads at 4.5 to 1 or more on the page background`(scheme: ColorScheme) {
        let ratio = Self.contrast(Color.accentPrimaryText.resolved(in: scheme),
                                  Color.backgroundColor.resolved(in: scheme))

        #expect(ratio >= 4.5)
    }

    @Test(arguments: await [Color.accentPrimary, .accentPrimaryDeep], [ColorScheme.light, .dark])
    func `label on honey reads at 4.5 to 1 or more on both gradient stops`(fill: Color, scheme: ColorScheme) {
        let ratio = Self.contrast(Color.onAccentPrimary.resolved(in: scheme), fill.resolved(in: scheme))

        #expect(ratio >= 4.5)
    }

    /// WCAG relative luminance of an sRGB colour.
    private static func luminance(_ color: Color.Resolved) -> Double {
        func linear(_ channel: Float) -> Double {
            let value = Double(channel)
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(color.red) + 0.7152 * linear(color.green) + 0.0722 * linear(color.blue)
    }

    private static func contrast(_ first: Color.Resolved, _ second: Color.Resolved) -> Double {
        let (a, b) = (luminance(first), luminance(second))
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }
}
