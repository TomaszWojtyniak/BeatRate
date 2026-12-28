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

    public var body: some View {
        let state = viewModel.state
        List {
            Section {
                ForEach(MusicPlayer.allCases, id: \.self) { player in
                    Button { viewModel.send(action: .choose(player)) } label: { row(player) }
                        .buttonStyle(.plain)
                }
                .disabled(state.pending != nil)
            } header: {
                header
            } footer: {
                if let failure = state.failure {
                    Text(failure.message).textStyle(.caption, color: Color.errorRed)
                }
            }

            if state.offersSettings {
                Button(String(localized: .pickerOpenSettings)) {
                    viewModel.send(action: .openSettings)
                    guard let url = URL.appSettings else { return }
                    openURL(url)
                }
            }
        }
        // In Settings the bar names the page; on first launch the header does.
        .navigationTitle(isOnboarding ? "" : String(localized: .pickerTitle))
        .toolbarTitleDisplayMode(.inline)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            if isOnboarding {
                Text(.pickerHeaderTitle)
                    .textStyle(.pageTitle, color: Color.primary)
                    .accessibilityAddTraits(.isHeader)
            }
            Text(isOnboarding ? LocalizedStringResource.pickerHeaderSubtitleOnboarding : .pickerHeaderSubtitle)
                .textStyle(.body, color: Color.secondary)
        }
        .textCase(nil)
        .padding(.top, isOnboarding ? Spacing.lg : 0)
        .padding(.bottom, Spacing.sm)
    }

    private func row(_ player: MusicPlayer) -> some View {
        HStack(spacing: Spacing.sm) {
            Image(player.logo, bundle: .module)
                .resizable()
                .scaledToFit()
                .frame(width: Size.playerLogo, height: Size.playerLogo)
                .clipShape(.rect(cornerRadius: Radius.medium))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(player.displayName).textStyle(.headline)
                Text(player.subtitle).textStyle(.detail)
            }
            Spacer(minLength: 0)
            if viewModel.state.pending == player {
                ProgressView()
            } else if viewModel.state.current == player {
                Image(systemName: "checkmark").textStyle(.headline, color: Color.ink)
            }
        }
        .padding(.vertical, Spacing.xxs)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(viewModel.state.current == player ? .isSelected : [])
    }
}

private extension MusicPlayer {
    var logo: String {
        switch self {
        case .appleMusic: "apple_music_logo_icon"
        case .spotify: "spotify_logo_icon"
        }
    }

    var subtitle: LocalizedStringResource {
        switch self {
        case .appleMusic: .pickerAppleMusicSubtitle
        case .spotify: .pickerSpotifySubtitle
        }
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
