//
//  MusicPlayerPickerView.swift
//  Onboarding
//

#if !LOGIC_ONLY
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

    @Environment(\.isRegularWidth) private var isRegularWidth
    @State private var windowHeight: CGFloat = 0
    @State private var isWide = false

    private var cardsLayout: AnyLayout {
        isWide ? AnyLayout(HStackLayout(alignment: .top, spacing: Spacing.md))
               : AnyLayout(VStackLayout(spacing: Spacing.md))
    }

    public var body: some View {
        ZStack {
            OnboardingPickerBackground(isOnboarding: isOnboarding)

            ScrollView {
                VStack(spacing: Spacing.xl) {
                    OnboardingPickerHeader(isOnboarding: isOnboarding)

                    GlassEffectContainer(spacing: Spacing.md) {
                        // Side by side when the window is wide, so the cards use the
                        // width without stretching their text.
                        cardsLayout {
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
                        Button {
                            viewModel.send(action: .openSettings)
                            guard let url = URL.appSettings else { return }
                            openURL(url)
                        } label: {
                            Text(String(localized: .pickerOpenSettings))
                                .foregroundStyle(Color.onAccentPrimary)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color.accentPrimary)
                    }

                    Spacer(minLength: Spacing.xl)
                }
                .padding(.horizontal, Spacing.lg)
                .padding(.top, Spacing.xl)
                .readableContentWidth()
                // A regular width centres the picker in the window instead of
                // leaving it at the top of a large, empty screen.
                .frame(minHeight: isRegularWidth ? windowHeight : nil)
            }
            .scrollBounceBehavior(.basedOnSize)
            .onGeometryChange(for: CGSize.self) { $0.size } action: {
                windowHeight = $0.height
                isWide = $0.width > $0.height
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
