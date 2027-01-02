//
//  TabsView.swift
//  AppRootUI
//

#if !LOGIC_ONLY
import AppRoot
import CoreApp
import CoreUI
import SwiftUI

/// The tab bar, driven by Core: a tap is sent as selectTab, and Core decides what it does
/// (switch tabs, or back to the first screen on a second tap of the selected one).
struct TabsView: View {
    let tabs: TabNavigator
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView(selection: Binding(get: { tabs.state.selected }, set: { tabs.send(action: .selectTab($0)) })) {
            Tab(String(localized: .tabHome), systemImage: "house", value: MainTab.home) { needsMusic(.home) }
            Tab(String(localized: .tabLibrary), systemImage: "square.stack", value: MainTab.account) {
                StackView(navigator: tabs.stack(for: .account))
            }
            // The system gives a search tab its name, symbol and place.
            Tab(value: MainTab.search, role: .search) { needsMusic(.search) }
        }
        // Without this the search tab shows no field on iOS 27.
        .tabViewSearchActivation(.searchTabSelection)
        // A tab bar on iPhone; on iPad and Mac it can be a sidebar.
        .tabViewStyle(.sidebarAdaptable)
        #if os(iOS)
        .tabBarMinimizeBehavior(.onScrollDown)
        #endif
        // The tab bar is glass of its own, so the covers under it aren't blurred as well. The
        // fade under the navigation bar stays (`RootView`): without it the title lies on the covers.
        .scrollEdgeEffectHidden(true, for: .bottom)
        .environment(\.presenter, Presenter(tabs: tabs))
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { tabs.send(action: .sceneBecameActive) }
        }
    }

    /// Home and Search have nothing to show without Apple Music; the Library stays open.
    @ViewBuilder private func needsMusic(_ tab: MainTab) -> some View {
        if tabs.state.hasMusicAccess {
            StackView(navigator: tabs.stack(for: tab))
        } else {
            MusicAccessUnavailableView(tabs: tabs)
        }
    }
}
#endif

#if !LOGIC_ONLY
extension Presenter {
    /// Legacy screens' sheets and alerts, held by the tab navigator.
    init(tabs: TabNavigator) {
        self.init(
            sheets: { tabs.state.sheets },
            present: { tabs.send(action: .present($0)) },
            dismiss: { tabs.send(action: .dismiss($0)) },
            alert: { tabs.state.alert },
            answerAlert: { tabs.send(action: $0 ? .confirmAlert : .cancelAlert) },
            model: { tabs.sheetModel($0) }
        )
    }
}
#endif
