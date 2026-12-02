//
//  SearchViewModel+Introspection.swift
//  Search
//

import IntrospectionKit

extension SearchViewModel: IntrospectionProviding {
    public var introspectionNode: any IntrospectionNode { Node(viewModel: self) }

    private struct Node: IntrospectionNode {
        let viewModel: SearchViewModel
        var name: String { "Search" }
        var state: any Encodable { viewModel.state }
        var actions: [IntrospectionAction] {
            [
                IntrospectionAction("Query", input: QueryInput.self) { viewModel.send(action: .query($0.text)) },
                IntrospectionAction("Scope", input: ScopeInput.self) { viewModel.send(action: .scope($0.scope)) },
                // What the screen shows decides the source: results while typing, recents otherwise.
                IntrospectionAction("OpenAlbum", input: IdInput.self) {
                    viewModel.send(action: .openAlbum(id: $0.id, source: viewModel.state.query.isEmpty ? .searchRecent : .searchResult))
                },
                IntrospectionAction("OpenArtist", input: IdInput.self) { viewModel.send(action: .openArtist(id: $0.id)) },
                IntrospectionAction("ClearRecents") { viewModel.send(action: .askToClearRecents) },
            ]
        }
    }
}

nonisolated struct QueryInput: IntrospectionInput {
    let text: String
    static let fields = ["text"]
}

nonisolated struct ScopeInput: IntrospectionInput {
    let scope: SearchViewModel.Scope
    static let fields = ["scope"]
}

nonisolated struct IdInput: IntrospectionInput {
    let id: String
    static let fields = ["id"]
}
