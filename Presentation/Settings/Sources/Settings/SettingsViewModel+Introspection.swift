//
//  SettingsViewModel+Introspection.swift
//  Settings
//

import IntrospectionKit

extension SettingsViewModel: IntrospectionProviding {
    public var introspectionNode: any IntrospectionNode { Node(viewModel: self) }

    private struct Node: IntrospectionNode {
        let viewModel: SettingsViewModel
        var name: String { "Settings" }
        var state: any Encodable { viewModel.state }
        var actions: [IntrospectionAction] {
            [
                IntrospectionAction("SetAnalytics", input: AnalyticsInput.self) {
                    viewModel.send(action: .setAnalytics($0.enabled))
                },
                IntrospectionAction("ChangePlayer") { viewModel.send(action: .changePlayer) },
                IntrospectionAction("Logout") { viewModel.send(action: .logout) },
                IntrospectionAction("DeleteAccount") { viewModel.send(action: .deleteAccount) },
                IntrospectionAction("Close") { viewModel.send(action: .close) },
            ]
        }
    }
}

nonisolated struct AnalyticsInput: IntrospectionInput {
    let enabled: Bool
    static let fields = ["enabled"]
}
