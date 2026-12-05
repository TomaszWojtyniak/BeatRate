//
//  StackNavigator+Introspection.swift
//  AppRoot
//

import IntrospectionKit

extension StackNavigator: IntrospectionProviding {
    public var introspectionNode: any IntrospectionNode { Node(navigator: self) }

    /// Lends goBack to whatever screen is on top; popTo stays a SwiftUI detail.
    private struct Node: IntrospectionNode {
        let navigator: StackNavigator
        var name: String { "Stack" }
        var state: any Encodable { ["depth": navigator.state.path.count] }
        var actions: [IntrospectionAction] {
            [IntrospectionAction("goBack") { navigator.send(action: .goBack) }]
        }
        var child: (any IntrospectionNode)? {
            switch navigator.top {
            case .account(let account): account.introspectionNode
            case .accountGuest(let guest): guest.introspectionNode
            case .home(let home): home.introspectionNode
            case .search(let search): search.introspectionNode
            case .sectionGrid(let grid): grid.introspectionNode
            case .album(let album): album.introspectionNode
            case .artist(let artist): artist.introspectionNode
            }
        }
    }
}
