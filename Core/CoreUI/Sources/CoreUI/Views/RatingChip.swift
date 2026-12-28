//
//  RatingChip.swift
//  CoreUI
//
//  Created by Tomasz Wojtyniak on 23/06/2026.
//

import SwiftUI

/// The user's rating on a cover: the number on a near-black plate. Presentational only.
struct RatingChip: View {
    /// On the 0…10 scale.
    let rating: Double

    var body: some View {
        Text(rating.score)
            .textStyle(.badge, color: .white)
            .padding(.horizontal, Spacing.xs)
            .padding(.vertical, Spacing.xxs)
            .background(Color.ratingBadge, in: .rect(cornerRadius: Radius.small))
    }
}

#Preview {
    RatingChip(rating: 9.1)
        .padding()
}
