//
//  SheetDetents.swift
//  CoreUI
//
//  Created by Claude on 17/12/2026.
//

import SwiftUI

/// The detents of a sheet that is a half-height card over a compact window (iPhone)
/// and a centred form sheet over a regular one (iPad, iPhone Duo opened). With
/// `.medium` a sheet over a regular window sits at the bottom of the large screen,
/// mostly empty glass over the screen below it; only `.large` gives the form sheet.
public enum SheetDetents {
    /// `compact` when the sheet is presented from a compact window, `[.large]` from a
    /// regular one. Pass the size class of the view that presents the sheet: inside
    /// the sheet it is the sheet's own, which can be compact over a regular window.
    public static func detents(_ compact: Set<PresentationDetent>,
                               presentedFrom sizeClass: UserInterfaceSizeClass?) -> Set<PresentationDetent> {
        sizeClass == .regular ? [.large] : compact
    }
}

public extension View {
    /// A sheet that is a half-height card over a compact window and a centred form
    /// sheet over a regular one (`SheetDetents.detents`), on the page background: the
    /// glass of a half-height card lets what is under the sheet show through its rows
    /// (a yellow button as a blur behind a link).
    func adaptiveSheet(_ compact: Set<PresentationDetent>,
                       presentedFrom sizeClass: UserInterfaceSizeClass?) -> some View {
        presentationDetents(SheetDetents.detents(compact, presentedFrom: sizeClass))
            .presentationBackground(Color.backgroundColor)
    }
}
