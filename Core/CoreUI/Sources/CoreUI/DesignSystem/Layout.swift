//
//  Layout.swift
//  CoreUI
//
//  Fixed pixel sizes and stroke widths used across the app. Pair with
//  `Spacing` and `Radius` for a complete layout vocabulary.
//

import Foundation
import CoreGraphics

/// Fixed component sizes — avatars, thumbnails, touch targets, hero artwork.
/// Use as: `.frame(width: Size.thumbnailLarge, height: Size.thumbnailLarge)`.
public enum Size {
    /// 25 — third-party service connector icon (Apple Music, Spotify) in Settings rows.
    public static let connectorIcon:  CGFloat = 25
    /// 44 — minimum tappable touch target (Apple HIG), small chip / button square.
    public static let touchTarget:    CGFloat = 44
    /// 56 — search-row album cover.
    public static let thumbnailSmall: CGFloat = 56
    /// 84 — Account profile avatar.
    public static let avatar:         CGFloat = 84
    /// 124 — Login / Splash logomark square.
    public static let logomark:       CGFloat = 124
    /// 22 — SF Symbol inset within a gradient icon square (Onboarding permission explainer).
    public static let logomarkInset:  CGFloat = 22
    /// 138 — HomeSection grid album thumbnail.
    public static let thumbnailLarge: CGFloat = 138
    /// 280 — AlbumDetails hero cover.
    public static let coverHero:      CGFloat = 280
    /// 340 — AlbumDetails hero cover beside the title on a wide window.
    public static let coverHeroLarge: CGFloat = 340
    /// 140 — narrowest cover in a shelf on a regular width; sets how many columns fit.
    public static let shelfItemMin:   CGFloat = 140
    /// 40 — how much of the next cover a shelf shows at its trailing edge.
    public static let shelfPeek:      CGFloat = 40
    /// 54 — Sign-In-with-Apple button height (Apple HIG).
    public static let signInButton:   CGFloat = 54
    /// 22 — Width of the leading numeric column in tracklist rows
    /// (track number + matching alignment slot for the expand/collapse label).
    public static let trackNumberColumn: CGFloat = 22
    /// 680 — widest a single column of cards and text grows on a wide screen
    /// (iPhone Duo opened, landscape). Use through `.readableContentWidth()`.
    public static let readableContent: CGFloat = 680
    /// 560 — narrowest compact window that `AdaptiveSplit` still shows as two
    /// halves: wider than any iPhone in portrait and iPhone Duo's outer display
    /// (466), narrower than a sheet on iPhone Duo opened tall.
    public static let splitMinWidth:  CGFloat = 560
    /// Widest the wordmark draws; its artwork would otherwise fill a wide window
    /// and push the splash past the bottom edge.
    public static let wordmark:       CGFloat = 360
    /// 440 — a panel that stays put beside a scrolling list in a wide window (the
    /// album's cover, title, rating and play link beside its tracks on iPad in
    /// landscape). Room for the largest hero cover with its padding.
    public static let sidePanel:      CGFloat = 440
    /// 800 × 600 — smallest Mac window. A Mac window always has a regular width, so
    /// the album keeps its side panel (440) beside the tracks however narrow the
    /// window gets; below this the tracks squeeze to a column of letters.
    public static let windowMin = CGSize(width: 800, height: 600)
}

/// Decorative halo / blurred-circle dimensions.
/// Halos are visually-tuned shapes; tokens here keep call sites consistent.
/// Use as: `.frame(width: Halo.small, height: Halo.small)`.
public enum Halo {
    /// 260 — Login screen halo behind the logomark.
    public static let small:         CGFloat = 260
    /// 300 — Account profile-card halo behind the avatar.
    public static let medium:        CGFloat = 300
    /// 320 — Splash screen halo behind the logomark.
    public static let large:         CGFloat = 320
    /// 360 — Mesh background secondary (blue) halo.
    public static let meshSecondary: CGFloat = 360
    /// 420 — Mesh background primary (honey) halo.
    public static let meshPrimary:   CGFloat = 420
    /// 402 × 874 — the window the mesh halos were tuned on (a portrait iPhone).
    /// A larger window scales them up so they still reach its edges.
    public static let meshReference = CGSize(width: 402, height: 874)
    /// −160 × −240 — where the primary halo's centre sits from the window's centre
    /// in `meshReference`; other windows stretch it along each axis.
    public static let meshPrimaryOffset = CGSize(width: -160, height: -240)
    /// 160 × 280 — where the secondary halo's centre sits from the window's centre
    /// in `meshReference`; other windows stretch it along each axis.
    public static let meshSecondaryOffset = CGSize(width: 160, height: 280)
}

/// Blur radii for halos and decorative softening.
/// Use as: `.blur(radius: Blur.haloMedium)`.
public enum Blur {
    /// 2 — content dim while a loading HUD is on top.
    public static let contentDim:    CGFloat = 2
    /// 36 — Login halo blur.
    public static let haloSmall:     CGFloat = 36
    /// 40 — Splash / Account halo blur.
    public static let haloMedium:    CGFloat = 40
    /// 80 — Mesh background halo blur (standard mode).
    public static let meshStandard:  CGFloat = 80
}

/// Stroke / border widths.
/// Use as: `.stroke(Color.surfaceStroke, lineWidth: Stroke.hairline)`.
public enum Stroke {
    /// 0.5 — hairline borders, dividers, chip outlines.
    public static let hairline: CGFloat = 0.5
    /// 1 — standard inner highlight or edge stroke.
    public static let thin:     CGFloat = 1
    /// 3 — thick decorative ring (Account avatar conic).
    public static let thick:    CGFloat = 3
}
