//
//  Typography.swift
//  CoreUI
//
//  Named text styles. SF Pro throughout; its Expanded width is the brand's voice and is
//  kept for titles and scores. Every role but `score` follows Dynamic Type.
//

import SwiftUI

public enum AppTextStyle: CaseIterable {
    // MARK: Titles

    /// `.largeTitle` heavy expanded: the album's title, the wordmark on the splash.
    case display
    /// `.largeTitle` bold expanded: an artist's name, the explainer's title.
    case pageTitle
    /// `.title` bold expanded: a sheet's or an empty Library's title.
    case title
    /// `.title2` bold: a section ("New Releases", "Tracks").
    case section

    // MARK: Numbers

    /// 60 pt heavy expanded: the rating on the album page.
    case score
    /// `.title2` heavy expanded: a number with a label under it.
    case stat
    /// `.title3` bold expanded: a rating at the end of a row, initials.
    case value
    /// `.footnote` bold expanded: the rating on a cover.
    case badge

    // MARK: Text

    /// `.headline`: a row's title, a button's label.
    case headline
    /// `.title3` semibold: the artist under the album's title.
    case artist
    /// `.body`: running text.
    case body
    /// `.subheadline` semibold: the title under a cover, a small button.
    case itemTitle
    /// `.subheadline`: supporting text. Secondary.
    case detail
    /// `.footnote` semibold: a small label over a number.
    case captionEmphasis
    /// `.footnote`: helper text, the artist under a cover. Secondary.
    case caption

    // MARK: Symbols

    /// `.title3`: a symbol beside text.
    case icon
    /// 36 pt: the note on a cover that has no picture.
    case iconPlaceholder

    public var font: Font {
        switch self {
        case .display: .largeTitle.weight(.heavy).width(.expanded)
        case .pageTitle: .largeTitle.weight(.bold).width(.expanded)
        case .title: .title.weight(.bold).width(.expanded)
        case .section: .title2.weight(.bold)
        case .score: .system(size: 60, weight: .heavy).width(.expanded)
        case .stat: .title2.weight(.heavy).width(.expanded)
        case .value: .title3.weight(.bold).width(.expanded)
        case .badge: .footnote.weight(.bold).width(.expanded)
        case .headline: .headline
        case .artist: .title3.weight(.semibold)
        case .body: .body
        case .itemTitle: .subheadline.weight(.semibold)
        case .detail: .subheadline
        case .captionEmphasis: .footnote.weight(.semibold)
        case .caption: .footnote
        case .icon: .title3
        case .iconPlaceholder: .system(size: 36)
        }
    }

    /// Whether the role is supporting text. Hierarchical styles, not fixed colours, so a
    /// container can recolour both levels (`onSleeve()` makes them white).
    public var isSecondary: Bool { self == .detail || self == .caption }
}

public extension View {
    /// A named text style in the role's own level of the surrounding foreground style.
    func textStyle(_ style: AppTextStyle) -> some View {
        textStyle(style, color: style.isSecondary ? HierarchicalShapeStyle.secondary : .primary)
    }

    /// A named text style in another colour: an accent, a tertiary symbol.
    func textStyle(_ style: AppTextStyle, color: some ShapeStyle) -> some View {
        font(style.font).foregroundStyle(color)
    }
}

public extension Double {
    /// A rating as the app writes it everywhere: one decimal, in the user's locale.
    var score: String { formatted(.number.precision(.fractionLength(1))) }
}
