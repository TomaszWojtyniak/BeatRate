//
//  ReadableContentWidth.swift
//  CoreUI
//
//  Created by Claude on 13/12/2026.
//

import SwiftUI

public extension View {
    /// Caps a single column at `Size.readableContent` and centres it, so cards and
    /// text keep their iPhone proportions when the window is wide (iPhone Duo
    /// opened, landscape). On a compact width it changes nothing.
    /// Pass `nil` to let the column run full width, e.g. once it is split into two.
    func readableContentWidth(_ maxWidth: CGFloat? = Size.readableContent) -> some View {
        frame(maxWidth: maxWidth)
            .frame(maxWidth: .infinity)
    }

    /// Scrolls the content only when it doesn't fit vertically — for screens laid
    /// out to fill a portrait iPhone (`Spacer`s, centred hero) that must still work
    /// in a short window (landscape, iPhone Duo folded like a laptop).
    func scrollsWhenTooTall() -> some View {
        ViewThatFits(in: .vertical) {
            self
            ScrollView { self }
                .scrollBounceBehavior(.basedOnSize)
        }
    }
}
