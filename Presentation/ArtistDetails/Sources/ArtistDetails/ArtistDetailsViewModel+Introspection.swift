//
//  ArtistDetailsViewModel+Introspection.swift
//  ArtistDetails
//

import IntrospectionKit

extension ArtistDetailsViewModel: IntrospectionProviding {
    public var introspectionNode: any IntrospectionNode { Node(viewModel: self) }

    private struct Node: IntrospectionNode {
        let viewModel: ArtistDetailsViewModel
        var name: String { "ArtistDetails" }
        var state: any Encodable { viewModel.state }
        var actions: [IntrospectionAction] {
            [
                IntrospectionAction("OpenAlbum", input: AlbumIdInput.self) { viewModel.send(action: .openAlbum(id: $0.id)) },
                IntrospectionAction("SeeAll", input: SectionInput.self) { viewModel.send(action: .seeAll($0.section)) },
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
    let section: ArtistSection.Kind
    static let fields = ["section"]
}
