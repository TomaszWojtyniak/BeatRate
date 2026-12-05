//
//  SectionGridViewModel+Introspection.swift
//  AppRoot
//

import IntrospectionKit

extension SectionGridViewModel: IntrospectionProviding {
    public var introspectionNode: any IntrospectionNode { Node(viewModel: self) }

    private struct Node: IntrospectionNode {
        let viewModel: SectionGridViewModel
        var name: String { "SectionGrid" }
        var state: any Encodable { viewModel.state }
        var actions: [IntrospectionAction] {
            [IntrospectionAction("OpenAlbum", input: AlbumIdInput.self) { viewModel.send(action: .openAlbum(id: $0.id)) }]
        }
    }
}

nonisolated struct AlbumIdInput: IntrospectionInput {
    let id: String
    static let fields = ["id"]
}
