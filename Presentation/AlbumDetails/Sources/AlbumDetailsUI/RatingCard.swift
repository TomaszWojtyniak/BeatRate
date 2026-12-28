//
//  RatingCard.swift
//  AlbumDetailsUI
//

#if !LOGIC_ONLY
import AlbumDetails
import CoreUI
import SwiftUI

/// The user's rating beside the listeners' average, and the slider that sets it: slide, lift,
/// saved. It sits on the sleeve's colour. A guest gets a button that asks them to sign in.
public struct RatingCard: View {
    /// What Core holds: the stored rating, or the one being saved. 0 is not rated.
    let rating: Double
    let average: Double?
    let isLoggedIn: Bool
    /// False until the stored rating is known.
    let isLoaded: Bool
    /// False where nothing is saved yet, in the onboarding.
    let saysSaved: Bool
    let onRate: (Double) -> Void

    /// What the slider shows while a finger is on it (decision 14).
    @State private var draft = 0.0
    @State private var isShowingSaved = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(rating: Double, average: Double?, isLoggedIn: Bool, isLoaded: Bool, saysSaved: Bool = true,
                onRate: @escaping (Double) -> Void) {
        self.rating = rating
        self.average = average
        self.isLoggedIn = isLoggedIn
        self.isLoaded = isLoaded
        self.saysSaved = saysSaved
        self.onRate = onRate
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top) { mine; Spacer(minLength: Spacing.md); listeners }
                VStack(alignment: .leading, spacing: Spacing.sm) { mine; listeners }
            }
            if isLoggedIn {
                slider
                HStack {
                    if isShowingSaved {
                        Label(String(localized: rating == 0 ? .ratingRemoved : .ratingSaved), systemImage: "checkmark")
                            .textStyle(.captionEmphasis)
                    } else {
                        Text(verdict).textStyle(.caption)
                    }
                    Spacer(minLength: Spacing.xs)
                    if rating > 0 {
                        Button { save(0) } label: {
                            Text(.ratingRemove)
                                .textStyle(.captionEmphasis)
                                .frame(minHeight: Size.touchTarget)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(String(localized: .ratingRemoveAccessibility))
                    }
                }
                .frame(minHeight: Size.touchTarget)
                .padding(.bottom, -Spacing.xs)
            } else {
                // Core refuses a guest's rating and asks them to sign in.
                Button { onRate(RatingScale.maximum) } label: {
                    Text(.ratingSignIn)
                        .textStyle(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .tint(.white)
            }
        }
        .padding(Spacing.lg)
        .background(Color.sleeveCard, in: .rect(cornerRadius: Radius.card))
        // Also after a failed save, which rolls the rating back.
        .onChange(of: rating, initial: true) { draft = rating }
    }

    private var slider: some View {
        Slider(value: $draft, in: 0...RatingScale.maximum, step: RatingScale.step) {
            Text(.ratingYourRating)
        } onEditingChanged: { isEditing in
            if !isEditing { save(draft) }
        }
        .labelsHidden()
        .tint(.white)
        .disabled(!isLoaded)
        .accessibilityValue(draft == 0 ? String(localized: .ratingNotRated)
                                       : String(localized: .ratingOutOfTen(rating: draft.score)))
        .sensoryFeedback(.selection, trigger: draft)
    }

    private var mine: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(.ratingYourRating).textStyle(.captionEmphasis)
            Text(draft.score)
                .textStyle(.score)
                .opacity(draft == 0 ? 0.4 : 1)
                .contentTransition(reduceMotion ? .identity : .numericText(value: draft))
                .animation(reduceMotion ? nil : AppAnimation.quick, value: draft)
        }
        .fixedSize()
        .accessibilityHidden(true) // the slider says it
    }

    private var listeners: some View {
        VStack(alignment: .trailing, spacing: Spacing.xxs) {
            Text(.ratingListeners).textStyle(.captionEmphasis)
            Text(average?.score ?? "–").textStyle(.stat)
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
    }

    private var verdict: LocalizedStringResource {
        switch RatingVerdict(rating: draft, average: average) {
        case .notRated: .ratingSlide
        case .noAverage: .ratingScale
        case .same: .ratingSame
        case .above(let gap): .ratingAbove(gap: gap.score)
        case .below(let gap): .ratingBelow(gap: gap.score)
        }
    }

    /// Sends the final value to Core (0 removes it) and says so for a moment. Optimistic: it
    /// shows before the write resolves; a failed one rolls the rating back in Core.
    private func save(_ value: Double) {
        guard value != rating else { return }
        onRate(value)
        guard saysSaved else { return }
        withAnimation(AppAnimation.quick) { isShowingSaved = true }
        AccessibilityNotification.Announcement(String(localized: value == 0 ? .ratingRemoved : .ratingSaved)).post()
        Task {
            try? await Task.sleep(for: .seconds(1.4))
            withAnimation(AppAnimation.standard) { isShowingSaved = false }
        }
    }
}

#Preview {
    RatingCard(rating: 8.5, average: 8, isLoggedIn: true, isLoaded: true) { _ in }
        .onSleeve()
        .padding()
        .background(Color.sleeveDefault)
}
#endif
