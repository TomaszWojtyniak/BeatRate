//
//  MusicPlayerPickerView.swift
//  Onboarding
//

#if os(iOS)
import SwiftUI
import Models
import CoreUI
import Onboarding

public struct MusicPlayerPickerView: View {
    let viewModel: MusicPlayerPickerViewModel
    @Environment(\.openURL) private var openURL

    public init(viewModel: MusicPlayerPickerViewModel) {
        self.viewModel = viewModel
    }

    private var isOnboarding: Bool { viewModel.state.mode == .onboarding }

    public var body: some View {
        ZStack {
            OnboardingPickerBackground(isOnboarding: isOnboarding)

            ScrollView {
                VStack(spacing: Spacing.xl) {
                    OnboardingPickerHeader(isOnboarding: isOnboarding)

                    GlassEffectContainer(spacing: Spacing.md) {
                        VStack(spacing: Spacing.md) {
                            ForEach(MusicPlayer.allCases, id: \.self) { player in
                                OnboardingPlayerCard(
                                    player: player,
                                    isOnboarding: isOnboarding,
                                    isSelected: viewModel.state.current == player,
                                    isPending: viewModel.state.pending == player,
                                    isDisabled: viewModel.state.pending != nil,
                                    onTap: { viewModel.send(action: .choose(player)) }
                                )
                            }
                        }
                    }

                    if let failure = viewModel.state.failure {
                        Text(failure.message)
                            .textStyle(.caption, color: Color.errorRed)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, Spacing.lg)
                    }

                    if viewModel.state.offersSettings {
                        Button(String(localized: .pickerOpenSettings)) {
                            viewModel.send(action: .openSettings)
                            guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                            openURL(url)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color.accentPrimary)
                    }

                    Spacer(minLength: Spacing.xl)
                }
                .padding(.horizontal, Spacing.lg)
                .padding(.top, Spacing.xl)
                .readableContentWidth()
            }
            .softScrollEdges()
        }
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(isOnboarding ? .dark : nil, for: .navigationBar)
        .toolbar(isOnboarding ? .hidden : .visible, for: .navigationBar)
        .navigationTitle(isOnboarding ? "" : String(localized: .pickerTitle))
        .toolbarTitleDisplayMode(.inline)
    }
}

private extension MusicPlayerPickerViewModel.Failure {
    var message: String {
        switch self {
        case .accessDenied(let player): String(localized: .pickerErrorAccessDenied(player: player.displayName))
        case .connect(let player): String(localized: .pickerErrorConnect(player: player.displayName))
        case .save: String(localized: .pickerErrorSave)
        }
    }
}
#endif
