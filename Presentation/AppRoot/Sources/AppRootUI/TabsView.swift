//
//  TabsView.swift
//  AppRootUI
//

#if os(iOS)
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
            ForEach(MainTab.allCases, id: \.self) { tab in
                Tab(value: tab, role: tab == .search ? .prominent : .none) {
                    if tab != .account && !tabs.state.hasMusicAccess {
                        MusicAccessUnavailableView(tabs: tabs)
                    } else {
                        StackView(navigator: tabs.stack(for: tab))
                    }
                } label: {
                    label(tab)
                }
            }
        }
        .tint(Color.accentPrimary)
        .environment(\.presenter, Presenter(tabs: tabs))
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { tabs.send(action: .sceneBecameActive) }
        }
    }

    @ViewBuilder private func label(_ tab: MainTab) -> some View {
        switch tab {
        case .home: Label(String(localized: .tabHome), systemImage: "house.fill")
        case .search: Label(String(localized: .tabSearch), systemImage: "magnifyingglass")
        case .account: Label(String(localized: .tabAccount), systemImage: "person.crop.circle")
        }
    }
}
#endif

#if os(iOS)
extension Presenter {
    /// Legacy screens' sheets and alerts, held by the tab navigator.
    init(tabs: TabNavigator) {
        self.init(
            sheets: { tabs.state.sheets },
            present: { tabs.send(action: .present($0)) },
            dismiss: { tabs.send(action: .dismiss($0)) },
            alert: { tabs.state.alert },
            showAlert: { tabs.showAlert($0, onConfirm: $1) },
            answerAlert: { tabs.send(action: $0 ? .confirmAlert : .cancelAlert) },
            model: { tabs.sheetModel($0) }
        )
    }
}
#endif
