//
//  BenefitRow.swift
//  CoreUI
//

import SwiftUI

/// A symbol beside what the app does for you: the guest's Library and the explainer.
public struct BenefitRow: View {
    private let systemImage: String
    private let title: LocalizedStringResource
    private let detail: LocalizedStringResource?
    private let tint: Color

    /// - Parameter tint: The symbol's colour: ink on a page, white on the brand blue.
    public init(systemImage: String, title: LocalizedStringResource, detail: LocalizedStringResource? = nil, tint: Color = .ink) {
        self.systemImage = systemImage
        self.title = title
        self.detail = detail
        self.tint = tint
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.md) {
            Image(systemName: systemImage)
                .textStyle(.icon, color: tint)
                .frame(width: Size.iconColumn)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(title).textStyle(.headline)
                if let detail { Text(detail).textStyle(.detail) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
