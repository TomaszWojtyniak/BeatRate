//
//  MusicAccessUnavailableView.swift
//  AppRootUI
//

#if os(iOS)
import AppRoot
import CoreUI
import SwiftUI
import UIKit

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
            Button(String(localized: .musicAccessOpenSettings)) {
                tabs.send(action: .openSystemSettings)
                guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                openURL(url)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.accentPrimary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .meshBackground()
    }
}
#endif
