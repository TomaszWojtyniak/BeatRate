//
//  AlbumPageLayout.swift
//  AlbumDetails
//

import CoreGraphics

/// How the album page uses its window: one column under an edge-to-edge sleeve on an iPhone
/// in portrait, the sleeve and rating beside the tracks where there is room. It reads the
/// window's size, never the device.
public struct AlbumPageLayout: Equatable {
    /// The page's margins.
    public static let margin: CGFloat = 20
    /// Two columns from here on.
    static let wideMinWidth: CGFloat = 660
    /// Below this a large sleeve above the rating pushes the rating off screen.
    static let lowHeight: CGFloat = 640
    static let columnMax: CGFloat = 520
    static let coverMin: CGFloat = 200

    /// The sleeve and rating beside (or, over a fold that runs across, above) the tracks.
    public let isWide: Bool
    /// A small sleeve beside the title instead of a large one above it.
    public let isLow: Bool
    /// The sleeve runs edge to edge. Only where no bar stands beside it.
    public let bleeds: Bool
    /// The width of the sleeve's column in a wide window without a fold.
    public let column: CGFloat
    /// The side of the sleeve, unless it bleeds.
    public let cover: CGFloat

    /// - Parameters:
    ///   - size: The page inside its safe area.
    ///   - sideBar: The trailing safe area, where iPhone Duo puts its bars.
    ///   - isShort: A compact height: an iPhone on its side.
    ///   - hasFold: The fold of an open iPhone Duo runs through the page.
    public init(size: CGSize, sideBar: CGFloat = 0, isShort: Bool = false, hasFold: Bool = false) {
        isWide = isShort || size.width > Self.wideMinWidth
        // A fold runs across a tall window, so each part gets half its height.
        let isStacked = hasFold && size.height > size.width
        isLow = isShort || (isWide && (isStacked ? size.height / 2 : size.height) < Self.lowHeight)
        bleeds = !isWide && sideBar < Self.margin
        column = min((size.width + sideBar) / 2, Self.columnMax)
        if isLow {
            cover = isShort ? 104 : 132
        } else {
            // As large as leaves the title, the rating and Play on screen.
            let room = CGSize(width: (isWide ? column : size.width) - Self.margin * 2,
                              height: size.height - (isWide ? 460 : 330))
            cover = max(Self.coverMin, min(room.width, room.height))
        }
    }
}
