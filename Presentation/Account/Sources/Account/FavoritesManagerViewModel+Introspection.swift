//
//  FavoritesManagerViewModel+Introspection.swift
//  Account
//

import IntrospectionKit

extension FavoritesManagerViewModel: IntrospectionProviding {
    public var introspectionNode: any IntrospectionNode { Node(viewModel: self) }

    private struct Node: IntrospectionNode {
        let viewModel: FavoritesManagerViewModel
        var name: String { "FavoritesManager" }
        var state: any Encodable { viewModel.state }
        var actions: [IntrospectionAction] {
            [
                IntrospectionAction("Query", input: QueryInput.self) { viewModel.send(action: .query($0.text)) },
                IntrospectionAction("Add", input: AlbumInput.self) { viewModel.send(action: .add(id: $0.id)) },
                IntrospectionAction("Remove", input: RemoveInput.self) { viewModel.send(action: .remove(at: $0.index)) },
                IntrospectionAction("Move", input: MoveInput.self) { viewModel.send(action: .move(from: $0.from, to: $0.to)) },
                IntrospectionAction("Save") { viewModel.send(action: .save) },
                IntrospectionAction("Cancel") { viewModel.send(action: .cancel) },
            ]
        }
    }
}

nonisolated struct QueryInput: IntrospectionInput {
    let text: String
    static let fields = ["text"]
}

nonisolated struct AlbumInput: IntrospectionInput {
    let id: String
    static let fields = ["id"]
}

nonisolated struct RemoveInput: IntrospectionInput {
    let index: Int
    static let fields = ["index"]
}

nonisolated struct MoveInput: IntrospectionInput {
    let from: Int
    let to: Int
    static let fields = ["from", "to"]
}
