//
//  AppNavigator+Introspection.swift
//  AppRoot
//

import CoreApp
import IntrospectionKit

extension AppNavigator: IntrospectionProviding {
    public var introspectionNode: any IntrospectionNode { Node(navigator: self) }

    /// The app's top level. Below it: the login sheet while it is up, else the consent
    /// alert while it covers the tabs, else the splash, the player picker or the tabs.
    private struct Node: IntrospectionNode {
        let navigator: AppNavigator
        var name: String { "App" }
        var state: any Encodable { navigator.state }
        var actions: [IntrospectionAction] { [] }
        var child: (any IntrospectionNode)? {
            let state = navigator.state
            if let prompt = navigator.loginPrompt { return LoginPrompt(navigator: navigator, prompt: prompt.introspectionNode) }
            if state.phase == .tabs && state.isAskingAnalyticsConsent { return AnalyticsConsent(navigator: navigator) }
            switch state.phase {
            case .splash: return navigator.splash.introspectionNode
            case .playerPicker: return Leaf(name: "PlayerPicker", navigator: navigator)
            case .tabs: return navigator.tabs.introspectionNode
            }
        }
    }

    /// The sign-in prompt's own node, plus `dismiss` (the swipe-down), which the sheet lends.
    private struct LoginPrompt: IntrospectionNode {
        let navigator: AppNavigator
        let prompt: any IntrospectionNode
        var name: String { prompt.name }
        var state: any Encodable { prompt.state }
        var actions: [IntrospectionAction] {
            prompt.actions + [IntrospectionAction("dismiss") { navigator.send(action: .dismissLoginPrompt) }]
        }
    }

    private struct AnalyticsConsent: IntrospectionNode {
        let navigator: AppNavigator
        var name: String { "AnalyticsConsent" }
        var state: any Encodable { [String: String]() }
        var actions: [IntrospectionAction] {
            [
                IntrospectionAction("AllowAnalytics") { navigator.send(action: .allowAnalytics) },
                IntrospectionAction("DenyAnalytics") { navigator.send(action: .denyAnalytics) },
            ]
        }
    }
}

/// A screen still built the old way (phases 3–5 move it into Core): seen, not driven.
/// It has no state of its own, so it shows the app's — login, consent, player — which
/// is what a journey that ends on it wants to check.
private struct Leaf: IntrospectionNode {
    let name: String
    let navigator: AppNavigator
    var state: any Encodable { navigator.state }
    var actions: [IntrospectionAction] { [] }
}
