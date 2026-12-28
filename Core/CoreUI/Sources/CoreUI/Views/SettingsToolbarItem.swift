//
//  SettingsToolbarItem.swift
//  CoreUI
//

import SwiftUI

/// The gear in the corner of the Library, signed in or not.
public struct SettingsToolbarItem: ToolbarContent {
    private let action: () -> Void

    public init(action: @escaping () -> Void) {
        self.action = action
    }

    public var body: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button(String(localized: .toolbarSettings), systemImage: "gear", action: action)
        }
    }
}
