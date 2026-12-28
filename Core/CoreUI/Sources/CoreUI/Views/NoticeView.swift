//
//  NoticeView.swift
//  CoreUI
//

import SwiftUI

/// A whole screen that is empty or failed, with one way out.
public struct NoticeView: View {
    private let title: LocalizedStringResource
    private let systemImage: String
    private let message: LocalizedStringResource
    private let button: LocalizedStringResource
    private let action: () -> Void

    public init(title: LocalizedStringResource, systemImage: String, message: LocalizedStringResource,
                button: LocalizedStringResource, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.message = message
        self.button = button
        self.action = action
    }

    public var body: some View {
        ContentUnavailableView {
            Label { Text(title) } icon: { Image(systemName: systemImage) }
        } description: {
            Text(message)
        } actions: {
            Button(action: action) { Text(button) }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .tint(Color.inkFill)
        }
    }
}
