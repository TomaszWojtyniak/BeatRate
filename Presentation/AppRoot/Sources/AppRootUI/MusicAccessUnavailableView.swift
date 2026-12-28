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
        NoticeView(title: .musicAccessTitle, systemImage: "music.note", message: .musicAccessMessage,
                   button: .musicAccessOpenSettings) {
            tabs.send(action: .openSystemSettings)
            guard let url = URL.appSettings else { return }
            openURL(url)
        }
    }
}
#endif
