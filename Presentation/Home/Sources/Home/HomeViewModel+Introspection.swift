//
//  HomeViewModel+Introspection.swift
//  Home
//

import IntrospectionKit

extension HomeViewModel: IntrospectionProviding {
    public var introspectionNode: any IntrospectionNode { Node(viewModel: self) }

    private struct Node: IntrospectionNode {
        let viewModel: HomeViewModel
        var name: String { "Home" }
        var state: any Encodable { viewModel.state }
        var actions: [IntrospectionAction] {
            [
                IntrospectionAction("OpenAlbum", input: AlbumIdInput.self) { viewModel.send(action: .openAlbum(id: $0.id)) },
                IntrospectionAction("SeeAll", input: SectionInput.self) { viewModel.send(action: .seeAll(section: $0.section)) },
                IntrospectionAction("Refresh") { viewModel.send(action: .refresh) },
                IntrospectionAction("Retry") { viewModel.send(action: .retry) },
            ]
        }
    }
}

nonisolated struct AlbumIdInput: IntrospectionInput {
    let id: String
    static let fields = ["id"]
}

nonisolated struct SectionInput: IntrospectionInput {
    let section: String
    static let fields = ["section"]
}
