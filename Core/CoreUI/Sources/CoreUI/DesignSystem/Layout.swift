//
//  Layout.swift
//  CoreUI
//
//  Fixed component sizes. Pair with `Spacing` and `Radius`.
//

import CoreGraphics

public enum Size {
    /// 44: the smallest thing a finger can hit (Apple HIG).
    public static let touchTarget: CGFloat = 44
    /// 54: a cover or an artist's photo in a row.
    public static let rowCover: CGFloat = 54
    /// 56: the initials in the Library's header.
    public static let avatar: CGFloat = 56
    /// 48: a music player's logo in the picker.
    public static let playerLogo: CGFloat = 48
    /// 150: a cover in a shelf, or the narrowest in a grid. Scale it with `@ScaledMetric`.
    public static let shelfCover: CGFloat = 150
    /// 1.25: how much larger a shelf's covers are in a regular width.
    public static let shelfRegularScale: CGFloat = 1.25
    /// 260: the largest a shelf's cover grows with the text size.
    public static let shelfCoverMax: CGFloat = 260
    /// 150: the photo on an artist's page.
    public static let artistPhoto: CGFloat = 150
    /// 320: the narrowest column of rated albums; a wide window shows several.
    public static let listColumn: CGFloat = 320
    /// 72: the mark at the top of a sheet or the explainer.
    public static let mark: CGFloat = 72
    /// 120: the mark on the splash.
    public static let markLarge: CGFloat = 120
    /// 50: Sign in with Apple, as tall as a large system button.
    public static let signInButton: CGFloat = 50
    /// 30: the column of icons beside a list of benefits.
    public static let iconColumn: CGFloat = 30
    /// 24: the column of track numbers.
    public static let trackNumberColumn: CGFloat = 24
    /// 48: a track's row.
    public static let trackRow: CGFloat = 48
    /// 560: the widest a column of text grows in a wide window.
    public static let readableContent: CGFloat = 560
    /// 560: the narrowest compact window that `AdaptiveSplit` shows as two halves: wider
    /// than any iPhone in portrait and iPhone Duo's outer display (466), narrower than a
    /// sheet on iPhone Duo opened tall.
    public static let splitMinWidth: CGFloat = 560
    /// 760 × 520: the smallest Mac window.
    public static let windowMin = CGSize(width: 760, height: 520)
    /// 1240 × 820: a new Mac window.
    public static let windowDefault = CGSize(width: 1240, height: 820)
}
