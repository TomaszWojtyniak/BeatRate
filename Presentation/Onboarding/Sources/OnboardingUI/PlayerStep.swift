//
//  PlayerStep.swift
//  Onboarding
//

#if !LOGIC_ONLY
import CoreUI
import Models
import Onboarding
import SwiftUI

/// Where the user listens: their albums come from there, and open there.
struct PlayerStep: View {
    let viewModel: OnboardingViewModel

    var body: some View {
        List {
            Section {
                ForEach(MusicPlayer.allCases, id: \.self) { player in
                    Button { viewModel.send(action: .choosePlayer(player)) } label: { row(player) }
                        .buttonStyle(.plain)
                }
            } header: {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(.onboardingPlayerTitle)
                        .textStyle(.pageTitle, color: Color.primary)
                        .accessibilityAddTraits(.isHeader)
                    Text(.onboardingPlayerMessage).textStyle(.body, color: Color.secondary)
                }
                .fixedSize(horizontal: false, vertical: true)
                .textCase(nil)
                .padding(.bottom, Spacing.sm)
            } footer: {
                Text(.onboardingPlayerFooter)
            }
        }
    }

    private func row(_ player: MusicPlayer) -> some View {
        HStack(spacing: Spacing.sm) {
            PlayerLogo(player: player)
            Text(player.displayName).textStyle(.headline)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .textStyle(.captionEmphasis, color: .tertiary)
                .accessibilityHidden(true)
        }
        .padding(.vertical, Spacing.xxs)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
#endif
