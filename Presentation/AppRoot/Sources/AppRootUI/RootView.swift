//
//  RootView.swift
//  AppRootUI
//

#if !LOGIC_ONLY
import AppRoot
import CoreApp
import CoreUI
import LoginUI
import OnboardingUI
import SplashUI
import SwiftUI

/// The app's top level, as `AppNavigator` decides it: the splash, the player picker or
/// the tabs, with the consent alert and the login sheet over them.
public struct RootView: View {
    private let navigator: AppNavigator
    @Environment(\.isRegularWidth) private var isRegularWidth

    public init(navigator: AppNavigator) {
        self.navigator = navigator
    }

    public var body: some View {
        Group {
            switch navigator.state.phase {
            case .splash:
                SplashView(viewModel: navigator.splash)
                    .transition(.opacity)
            case .onboarding:
                if let onboarding = navigator.onboarding {
                    OnboardingView(viewModel: onboarding)
                        .transition(.opacity)
                }
            case .playerPicker:
                if let picker = navigator.playerPicker {
                    NavigationStack {
                        MusicPlayerPickerView(viewModel: picker)
                    }
                }
            case .tabs:
                TabsView(tabs: navigator.tabs)
                    .alert(Text(.analyticsConsentTitle), isPresented: .constant(navigator.state.isAskingAnalyticsConsent)) {
                        Button(String(localized: .analyticsConsentDeny)) { navigator.send(action: .denyAnalytics) }
                        Button(String(localized: .analyticsConsentAllow)) { navigator.send(action: .allowAnalytics) }
                    } message: {
                        Text(.analyticsConsentMessage)
                    }
            }
        }
        .animation(.default, value: navigator.state.phase)
        .tint(Color.ink)
        #if os(macOS)
        .frame(minWidth: Size.windowMin.width, minHeight: Size.windowMin.height)
        #endif
        // No scroll bars anywhere: on iPhone Duo's large screen they showed at the
        // edge of every column. Content that fits stays put instead of bouncing (a
        // shelf of one album, a short page); only what overflows scrolls. Under the top bar the
        // content fades out, with no hard line. Sheets presented below inherit all three.
        .scrollEdgeEffectStyle(.soft, for: .top)
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize, axes: [.horizontal, .vertical])
        // An item, not a flag: SwiftUI keeps the prompt's view model while the sheet animates out.
        .sheet(item: Binding(
            get: { navigator.loginPrompt },
            set: { if $0 == nil { navigator.send(action: .dismissLoginPrompt) } }  // swiped down
        )) { prompt in
            LoginPromptView(viewModel: prompt)
                .tint(Color.ink)
                .presentationDragIndicator(.visible)
                .adaptiveSheet([.medium, .large], overRegularWidth: isRegularWidth)
                .scrollEdgeEffectStyle(.soft, for: .top)
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize, axes: [.horizontal, .vertical])
        }
    }
}
#endif
