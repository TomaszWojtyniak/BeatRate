//
//  PlayerLogo.swift
//  Onboarding
//

#if !LOGIC_ONLY
import CoreUI
import Models
import SwiftUI

struct PlayerLogo: View {
    let player: MusicPlayer

    private var name: String {
        switch player {
        case .appleMusic: "apple_music_logo_icon"
        case .spotify: "spotify_logo_icon"
        }
    }

    var body: some View {
        Image(name, bundle: .module)
            .resizable()
            .scaledToFit()
            .frame(width: Size.playerLogo, height: Size.playerLogo)
            .clipShape(.rect(cornerRadius: Radius.medium))
            .accessibilityHidden(true)
    }
}
#endif
