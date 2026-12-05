//
//  AccountViewModel+Introspection.swift
//  Account
//

import IntrospectionKit

extension AccountViewModel: IntrospectionProviding {
    public var introspectionNode: any IntrospectionNode { Node(viewModel: self) }

    private struct Node: IntrospectionNode {
        let viewModel: AccountViewModel
        var name: String { "Account" }
        var state: any Encodable { viewModel.state }
        var actions: [IntrospectionAction] {
            [
                IntrospectionAction("Refresh") { viewModel.send(action: .refresh) },
                IntrospectionAction("OpenAlbum", input: AlbumInSectionInput.self) {
                    viewModel.send(action: .openAlbum(id: $0.id, section: $0.section))
                },
                IntrospectionAction("SeeAll", input: SectionInput.self) { viewModel.send(action: .seeAll($0.section)) },
                IntrospectionAction("ManageFavorites") { viewModel.send(action: .manageFavorites(source: "empty_slot")) },
                IntrospectionAction("EditProfile") { viewModel.send(action: .editProfile) },
                IntrospectionAction("ShareFavorites") { viewModel.send(action: .shareFavorites) },
                IntrospectionAction("OpenSettings") { viewModel.send(action: .openSettings) },
            ]
        }
    }
}

nonisolated struct AlbumInSectionInput: IntrospectionInput {
    let id: String
    let section: AccountSection.Kind
    static let fields = ["id", "section"]
}

nonisolated struct SectionInput: IntrospectionInput {
    let section: AccountSection.Kind
    static let fields = ["section"]
}
