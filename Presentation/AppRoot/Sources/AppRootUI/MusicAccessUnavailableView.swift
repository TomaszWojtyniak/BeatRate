//
//  MusicAccessUnavailableView.swift
//  AppRootUI
//

#if !LOGIC_ONLY
import AppRoot
import CoreUI
import SwiftUI

/// Home and Search without Apple Music access: why, and the way to Settings.
/// Account stays open so logout and account deletion are always reachable (App Review 5.1.1(v)).
struct MusicAccessUnavailableView: View {
    let tabs: TabNavigator
    @Environment(\.openURL) private var openURL

    var body: some View {
        ContentUnavailableView {
            Label(String(localized: .musicAccessTitle), systemImage: "music.note")
                .foregroundStyle(Color.primaryText)
        } description: {
            Text(.musicAccessMessage)
                .textStyle(.body, color: .secondaryText)
        } actions: {
            Button {
                tabs.send(action: .openSystemSettings)
                guard let url = URL.appSettings else { return }
                openURL(url)
            } label: {
                Text(String(localized: .musicAccessOpenSettings))
                    .foregroundStyle(Color.onAccentPrimary)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.accentPrimary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .meshBackground()
    }
}
#endif
