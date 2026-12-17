//
//  ShelfLayout.swift
//  CoreUI
//
//  Created by Claude on 13/12/2026.
//

import CoreGraphics

/// How a shelf of covers fills a wide window: a whole number of columns, each at
/// least `Size.shelfItemMin`, with `Size.shelfPeek` of the next cover showing at the
/// trailing edge so the row reads as scrollable (as Apple Music lays its shelves out).
public struct ShelfLayout: Equatable, Sendable {
    public let columns: Int
    public let itemWidth: CGFloat

    /// The layout for a shelf `width` wide whose first cover starts `margin` in.
    public static func fitting(
        width: CGFloat,
        margin: CGFloat = Spacing.lg,
        spacing: CGFloat = Spacing.sm,
        minItem: CGFloat = Size.shelfItemMin,
        peek: CGFloat = Size.shelfPeek
    ) -> ShelfLayout {
        let visible = max(0, width - margin - peek)
        // Each column is a cover and the gap after it; the peek follows the last gap.
        let columns = max(1, Int(visible / (minItem + spacing)))
        let itemWidth = max(minItem, visible / CGFloat(columns) - spacing)
        return ShelfLayout(columns: columns, itemWidth: itemWidth)
    }
}
