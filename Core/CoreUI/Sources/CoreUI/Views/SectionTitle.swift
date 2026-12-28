//
//  SectionTitle.swift
//  CoreUI
//

import SwiftUI

/// The title over a section of albums. With more albums than the section shows, it leads to
/// all of them. The section itself draws only the first `seeAllThreshold`.
public struct SectionTitle: View {
    /// How many albums a section with a "See all" shows.
    public static let seeAllThreshold = 10

    let name: String
    let count: Int
    let onSeeAll: (() -> Void)?

    public init(name: String, count: Int, onSeeAll: (() -> Void)?) {
        self.name = name
        self.count = count
        self.onSeeAll = onSeeAll
    }

    public var body: some View {
        if count > Self.seeAllThreshold, let onSeeAll {
            Button(action: onSeeAll) {
                HStack(spacing: Spacing.xxs) {
                    Text(name).textStyle(.section)
                    Image(systemName: "chevron.right").textStyle(.headline, color: .secondary)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint(String(localized: .homeSectionSeeAll))
            .accessibilityAddTraits(.isHeader)
        } else {
            Text(name)
                .textStyle(.section)
                .accessibilityAddTraits(.isHeader)
        }
    }
}
