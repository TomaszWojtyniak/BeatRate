//
//  AdaptiveSplit.swift
//  CoreUI
//
//  Created by Claude on 13/12/2026.
//

import SwiftUI

/// A screen of two parts that fills a portrait iPhone (`compact`) and, when the
/// window has room, shows the parts as two halves: side by side in a wide window,
/// one above the other in a tall regular one. On iOS 27.1+ in a regular width the
/// halves sit in an `ArrangementView`, which keeps each on its own side of the fold
/// of a partially folded iPhone Duo (book and laptop poses). Unfolded, the tall
/// halves lean towards each other, so they read as one centred block.
public struct AdaptiveSplit<Compact: View, Primary: View, Secondary: View>: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var isWide = false

    private let compact: Compact
    private let primary: Primary
    private let secondary: Secondary

    public init(
        @ViewBuilder compact: () -> Compact,
        @ViewBuilder primary: () -> Primary,
        @ViewBuilder secondary: () -> Secondary
    ) {
        self.compact = compact()
        self.primary = primary()
        self.secondary = secondary()
    }

    public var body: some View {
        Group {
            if horizontalSizeClass == .regular || isWide {
                split
            } else {
                compact
            }
        }
        .onGeometryChange(for: Bool.self) { $0.size.width > $0.size.height } action: { isWide = $0 }
    }

    @ViewBuilder
    private var split: some View {
        if #available(iOS 27.1, *), horizontalSizeClass == .regular {
            ArrangementView {
                pane(primary, alignment: isWide ? .center : .bottom)
            } secondary: {
                pane(secondary, alignment: isWide ? .center : .top)
            }
            .arrangementViewStyle(.split)
        } else if isWide {
            HStack(spacing: .zero) {
                pane(primary, alignment: .center)
                pane(secondary, alignment: .center)
            }
        } else {
            VStack(spacing: .zero) {
                pane(primary, alignment: .bottom)
                pane(secondary, alignment: .top)
            }
        }
    }

    private func pane(_ content: some View, alignment: Alignment) -> some View {
        VStack(spacing: Spacing.md) {
            content
        }
        .frame(maxWidth: Size.readableContent)
        .padding(Spacing.lg)
        .scrollsWhenTooTall()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
    }
}
