//
//  RateAlbumView.swift
//  AlbumDetails
//
//  Created by Tomasz Wojtyniak on 02/08/2025.
//

#if !LOGIC_ONLY
import SwiftUI
import CoreUI

struct RateAlbumView: View {

    /// What Core holds: the stored rating, or the one being saved.
    let rating: Double
    /// A guest's stars go to Core too, which asks them to sign in: no "Saved" for them.
    let canSave: Bool
    /// The listeners' average beside the stars, where no "Rating" tile shows it (the
    /// side panel in a wide window). The user's own rating then sits under the title.
    var showsAverage = false
    /// That average, nil until someone has rated the album.
    var average: Double?
    let onRate: (Double) -> Void

    /// The stars under a finger that has not let go yet (decision 14).
    @State private var preview: Double?
    @State private var showSavedFlash: Bool = false

    private var myRating: Double { preview ?? rating }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(alignment: .center, spacing: Spacing.sm) {
                Image("AppYellowLogomark")
                    .resizable()
                    .frame(width: Size.touchTarget, height: Size.touchTarget)
                    .appShadow(.accentGlow)

                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(myRating == 0 ? LocalizedStringResource.ratingTitle : .ratingYourRating)
                        .textStyle(.bodyEmphasis)

                    if myRating == 0 {
                        Text(.ratingHint)
                            .textStyle(.caption)
                    } else if showsAverage {
                        myRatingValue
                    }
                }

                Spacer(minLength: 0)

                if showsAverage {
                    averageValue
                } else if myRating > 0 {
                    myRatingValue
                }
            }

            StarRatingView(rating: Binding(get: { myRating }, set: { preview = $0 }), onRatingFinalized: finalize)
                .padding(.vertical, Spacing.xxs)

            if showSavedFlash {
                HStack(spacing: Spacing.xs) {
                    Image(systemName: myRating == 0 ? "xmark.circle.fill" : "checkmark.circle.fill")
                        .foregroundStyle(Color.accentPrimary)
                    Text(myRating == 0 ? LocalizedStringResource.ratingRemoved : .ratingSaved)
                        .textStyle(.captionEmphasis)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(Spacing.lg)
        .roundedMaterialBackground()
    }

    private var myRatingValue: some View {
        Text(myRating, format: .number.precision(.fractionLength(1)))
            .textStyle(.statValueCompact, color: .accentPrimary)
            .contentTransition(.numericText(value: myRating))
    }

    /// The "Rating" tile's label and value, moved into the card.
    private var averageValue: some View {
        VStack(alignment: .trailing, spacing: Spacing.xxs) {
            HStack(spacing: Spacing.xs) {
                Image(systemName: "star.fill")
                    .textStyle(.iconLabel, color: .accentPrimary)
                Text(String(localized: .albumTileRating).uppercased())
                    .textStyle(.label, foreground: .tertiary)
            }
            AverageRatingValue(average: average)
        }
        .accessibilityElement(children: .combine)
    }

    /// Sends the final value to Core (0 means remove) and flashes a confirmation.
    /// Optimistic: the flash fires before the write resolves; a failed write rolls the
    /// stars back in `AlbumDetailsViewModel`.
    private func finalize(_ value: Double) {
        onRate(value)
        preview = nil
        guard canSave else { return }
        withAnimation(AppAnimation.quick) {
            showSavedFlash = true
        }
        Task {
            try? await Task.sleep(for: .seconds(1.4))
            withAnimation(AppAnimation.standard) {
                showSavedFlash = false
            }
        }
    }
}

#Preview {
    VStack {
        RateAlbumView(rating: 8.5, canSave: true) { _ in }
    }
    .padding()
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color.backgroundColor)
}
#endif
