//
//  RoundedMaterialBackground.swift
//  CoreUI
//
//  Created by Tomasz Wojtyniak on 02/08/2025.
//

import SwiftUI

/// Rounded card background using iOS 26 Liquid Glass.
///
/// Liquid Glass handles its own translucency, edge highlights and depth, so the card
/// has no drop shadow: one under glass reads as a grey smudge on a light backdrop,
/// spreading wide on a large screen. Hero/profile tiles can opt into a faint honey
/// tint via `hi: true`.
public struct RoundedMaterialBackground: ViewModifier {
    /// When `true`, applies a faint honey tint to the glass for hero/profile tiles.
    let hi: Bool
    /// Corner radius of the glass shape.
    let cornerRadius: CGFloat

    public init(hi: Bool = false, cornerRadius: CGFloat = Radius.large) {
        self.hi = hi
        self.cornerRadius = cornerRadius
    }

    public func body(content: Content) -> some View {
        content
            .glassEffect(
                hi ? .regular.tint(Color.accentPrimary.opacity(0.35)) : .regular,
                in: .rect(cornerRadius: cornerRadius)
            )
    }
}

public extension View {
    /// Rounded Liquid Glass card.
    ///
    /// - Parameters:
    ///   - hi: Apply a faint honey tint to the glass — used on hero/profile tiles.
    ///   - cornerRadius: Corner radius of the glass shape.
    func roundedMaterialBackground(hi: Bool = false,
                                   cornerRadius: CGFloat = Radius.large) -> some View {
        modifier(RoundedMaterialBackground(hi: hi, cornerRadius: cornerRadius))
    }
}
