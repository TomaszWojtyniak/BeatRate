//
//  FavoritesShareViewModel+Introspection.swift
//  Account
//

import IntrospectionKit

extension FavoritesShareViewModel: IntrospectionProviding {
    public var introspectionNode: any IntrospectionNode { Node(viewModel: self) }

    private struct Node: IntrospectionNode {
        let viewModel: FavoritesShareViewModel
        var name: String { "FavoritesShare" }
        var state: any Encodable { viewModel.state }
        var actions: [IntrospectionAction] {
            [
                IntrospectionAction("ShareImage") { viewModel.send(action: .shareImage) },
                IntrospectionAction("Close") { viewModel.send(action: .close) },
            ]
        }
    }
}
