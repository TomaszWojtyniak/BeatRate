//
//  MainButton.swift
//  CoreUI
//

import SwiftUI

public extension View {
    /// The one filled button of a screen: the system's large prominent capsule in ink, or in
    /// white on a sleeve or the brand blue (then colour the label yourself). Give the label
    /// `.textStyle(.headline, color:)` and `.frame(maxWidth: .infinity)` to fill its column.
    func mainButton(fill: Color = .inkFill) -> some View {
        buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .tint(fill)
    }

    /// A small secondary button beside a title: the system's bordered capsule.
    func sideButton() -> some View {
        font(AppTextStyle.itemTitle.font)
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
    }
}
