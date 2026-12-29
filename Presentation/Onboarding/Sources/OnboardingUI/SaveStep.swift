//
//  SaveStep.swift
//  Onboarding
//

#if !LOGIC_ONLY
import CoreUI
import LoginUI
import Onboarding
import SwiftUI

/// The ratings just given, and the account that keeps them. "Maybe later" goes on as a guest.
struct SaveStep: View {
    let viewModel: OnboardingViewModel

    var body: some View {
        AdaptiveSplit {
            VStack(spacing: Spacing.xl) {
                covers
                text
                Spacer(minLength: 0)
                signIn
            }
            .padding(Spacing.lg)
            .scrollsWhenTooTall()
        } primary: {
            covers
            text
        } secondary: {
            signIn
        }
    }

    private var covers: some View {
        HStack(spacing: Spacing.sm) {
            ForEach(viewModel.state.rated) { album in
                AlbumCover(url: album.appleMusicAlbumData.coverUrl, rating: album.userRating)
                    .frame(maxWidth: Size.shelfCover)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var text: some View {
        VStack(spacing: Spacing.sm) {
            Text(.onboardingSaveTitle)
                .textStyle(.pageTitle)
                .accessibilityAddTraits(.isHeader)
            Text(.onboardingSaveMessage).textStyle(.body, color: .secondary)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var signIn: some View {
        if let login = viewModel.login { LoginActions(viewModel: login) }
    }
}
#endif
