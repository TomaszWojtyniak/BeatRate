//
//  Fitting.swift
//  CoreUI
//
//  Created by Claude on 17/12/2026.
//

import CoreGraphics

/// Sizes for an album cover that has to fit the column it sits in, whatever the
/// window: an iPhone, a half of iPhone Duo, the iPhone-compatibility window on iPad.
public enum CoverSize {
    /// A hero cover in a column `width` wide: `largest` (`Size.coverHero`, or
    /// `Size.coverHeroLarge` in a roomy column), but never wider than the column less
    /// its `padding` on each side. `largest` until the column has been measured.
    public static func hero(inColumn width: CGFloat, padding: CGFloat = Spacing.lg,
                            largest: CGFloat = Size.coverHero) -> CGFloat {
        guard width > 0 else { return largest }
        return max(.zero, min(largest, width - padding * 2))
    }

    /// A cover beside the title in a column `width` wide (a short window): at most
    /// `Size.thumbnailLarge`, and at most half of what the column leaves after its
    /// `padding` and the `gap`, so the title keeps the other half.
    /// `Size.thumbnailLarge` until the column has been measured.
    public static func besideTitle(inColumn width: CGFloat, padding: CGFloat = Spacing.lg,
                                   gap: CGFloat = Spacing.md) -> CGFloat {
        guard width > 0 else { return Size.thumbnailLarge }
        let free = width - padding * 2 - gap
        return max(.zero, min(Size.thumbnailLarge, free / 2))
    }
}

/// How much to shrink content that is `natural` wide so it fits `available`: 1 when
/// it fits or either width is not measured yet, and never more than 1, so content
/// only ever shrinks (a row of stars in a narrow half of iPhone Duo).
public enum FitScale {
    public static func toFit(natural: CGFloat, available: CGFloat) -> CGFloat {
        guard natural > available, available > 0 else { return 1 }
        return available / natural
    }
}
