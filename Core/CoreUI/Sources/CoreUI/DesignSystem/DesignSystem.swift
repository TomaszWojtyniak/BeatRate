//
//  DesignSystem.swift
//  CoreUI
//
//  Design tokens for the entire app. Use these instead of magic numbers in
//  `.padding(...)`, `VStack(spacing: ...)`, `.rect(cornerRadius: ...)`, etc.
//

import CoreGraphics

/// Six-step spacing scale. The outer margin of a page is not here: it is the system's,
/// through `.scenePadding(.horizontal)`.
public enum Spacing {
    /// 4: tightly related labels (title and subtitle).
    public static let xxs: CGFloat = 4
    /// 8: inside a row, a badge's distance from the cover's corner.
    public static let xs: CGFloat = 8
    /// 12: between a cover and its text, a section's title and its shelf.
    public static let sm: CGFloat = 12
    /// 16: between covers, the rows of a card.
    public static let md: CGFloat = 16
    /// 20: inside a card, the margins of the album page, a sheet and a brand screen.
    public static let lg: CGFloat = 20
    /// 28: between sections of a page.
    public static let xl: CGFloat = 28
}

/// Corner radii, larger as the thing they round gets larger.
public enum Radius {
    /// 8: a cover in a row, the rating badge.
    public static let small: CGFloat = 8
    /// 10: a cover in a shelf or a grid, an app logo.
    public static let medium: CGFloat = 10
    /// 16: the album page's large cover.
    public static let large: CGFloat = 16
    /// 24: the rating card, the share card.
    public static let card: CGFloat = 24
}
