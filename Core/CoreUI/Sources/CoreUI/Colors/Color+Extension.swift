//
//  Color+Extension.swift
//  CoreUI
//
//  The app's own colours. Text, separators and backgrounds are the system's (`.primary`,
//  `.secondary`, the default page background), so contrast, dark mode and materials
//  come from the system.
//

import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif

public extension Color {
    // MARK: Brand

    /// The brand's ink blue, the same in both modes: splash, explainer, share card.
    static let brand = Color(hex: 0x2337E6)

    /// Ink for text, links, symbols and the app's tint: the brand blue on light, a lighter
    /// one on dark, where the brand blue can't be read. `AccentColor` in the app's assets
    /// holds the same pair.
    static let ink = Color(light: 0x2337E6, dark: 0x97A4FF)

    /// Ink for a fill under white text: a screen's main button, initials, a switch.
    static let inkFill = Color(light: 0x2337E6, dark: 0x4A5EF8)

    // MARK: Covers

    /// Behind artwork while it loads.
    static let coverPlaceholder = Color.gray.opacity(0.3)

    /// The plate under the rating on a cover: near-black, so it reads on any artwork.
    static let ratingBadge = Color(hex: 0x0E1016)

    // MARK: The album page, coloured by its sleeve

    /// The page until the artwork's own colour is known, or when there is none.
    static let sleeveDefault = Color(hex: 0x2C3542)

    /// Supporting text on a sleeve colour. Reads at 4.5:1 on any colour `SleeveColor` gives.
    static let onSleeveSecondary = Color.white.opacity(0.8)

    /// The rating card on a sleeve colour.
    static let sleeveCard = Color.black.opacity(0.22)

    /// Lines between tracks on a sleeve colour.
    static let sleeveDivider = Color.white.opacity(0.2)

    // MARK: Status

    /// Error text, readable on both page backgrounds.
    static let errorRed = Color(light: 0xC82832, dark: 0xFF5F64)
}

public extension View {
    /// White text on a sleeve's colour or the brand blue: `.primary` is white, `.secondary`
    /// a little less so.
    func onSleeve() -> some View {
        foregroundStyle(.white, Color.onSleeveSecondary)
    }
}

extension Color {
    nonisolated init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }

    /// The system also resolves this on its background renderer, so neither the closure nor
    /// what it calls may be bound to the main actor.
    nonisolated init(light: UInt32, dark: UInt32) {
        #if os(macOS)
        self.init(nsColor: NSColor(name: nil) { @Sendable appearance in
            NSColor(Color(hex: appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light))
        })
        #else
        self.init(uiColor: UIColor { @Sendable traits in
            UIColor(Color(hex: traits.userInterfaceStyle == .dark ? dark : light))
        })
        #endif
    }
}
