//
//  TabNavigator+Introspection.swift
//  AppRoot
//

import CoreApp
import Foundation
import IntrospectionKit

extension TabNavigator: IntrospectionProviding {
    public var introspectionNode: any IntrospectionNode { Node(navigator: self) }

    /// Lends selectTab to every screen. Below it: the selected tab's stack, or, without
    /// Apple Music access, the explanation that Home and Search show instead.
    private struct Node: IntrospectionNode {
        let navigator: TabNavigator
        var name: String { "TabBar" }
        var state: any Encodable { navigator.state }
        var actions: [IntrospectionAction] {
            [IntrospectionAction("selectTab", input: SelectTabInput.self) { navigator.send(action: .selectTab($0.tab)) }]
        }
        var child: (any IntrospectionNode)? {
            let state = navigator.state
            if let alert = state.alert { return Alert(navigator: navigator, alert: alert) }
            if let sheet = state.sheets.last {
                let model = (navigator.sheetModel(sheet) as? any IntrospectionProviding)?.introspectionNode
                return Sheet(navigator: navigator, sheet: sheet, model: model)
            }
            if !state.hasMusicAccess && state.selected != .account { return MusicAccessUnavailable(navigator: navigator) }
            return navigator.stack(for: state.selected).introspectionNode
        }
    }

    /// The sheet on top: its view model's node when it has one, else its name. Lends dismiss
    /// (the swipe-down), so dismiss exists only while a sheet is up.
    private struct Sheet: IntrospectionNode {
        let navigator: TabNavigator
        let sheet: AppSheet
        let model: (any IntrospectionNode)?
        var name: String { model?.name ?? sheet.rawValue.prefix(1).uppercased() + sheet.rawValue.dropFirst() }
        var state: any Encodable { model?.state ?? [String: String]() }
        var actions: [IntrospectionAction] {
            (model?.actions ?? []) + [IntrospectionAction("dismiss") { navigator.send(action: .dismissTopSheet) }]
        }
    }

    private struct Alert: IntrospectionNode {
        let navigator: TabNavigator
        let alert: AppAlert
        var name: String { alert.rawValue.prefix(1).uppercased() + alert.rawValue.dropFirst() }
        var state: any Encodable { [String: String]() }
        var actions: [IntrospectionAction] {
            [
                IntrospectionAction("Confirm") { navigator.send(action: .confirmAlert) },
                IntrospectionAction("Cancel") { navigator.send(action: .cancelAlert) },
            ]
        }
    }

    private struct MusicAccessUnavailable: IntrospectionNode {
        let navigator: TabNavigator
        var name: String { "MusicAccessUnavailable" }
        var state: any Encodable { [String: String]() }
        var actions: [IntrospectionAction] {
            [IntrospectionAction("OpenSettings") { navigator.send(action: .openSystemSettings) }]
        }
    }
}

nonisolated struct SelectTabInput: IntrospectionInput {
    let tab: MainTab
    static let fields = ["tab"]

    private enum CodingKeys: CodingKey { case tab }

    /// An unknown tab is refused with the list of tabs, so whoever sent it can correct it.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let name = try container.decode(String.self, forKey: .tab)
        guard let tab = MainTab(rawValue: name) else {
            let tabs = MainTab.allCases.map(\.rawValue).joined(separator: ", ")
            throw DecodingError.dataCorruptedError(
                forKey: .tab, in: container, debugDescription: #"unknown tab "\#(name)"; tabs: \#(tabs)"#)
        }
        self.tab = tab
    }
}
