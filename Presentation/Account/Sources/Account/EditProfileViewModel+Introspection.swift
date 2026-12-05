//
//  EditProfileViewModel+Introspection.swift
//  Account
//

import IntrospectionKit

extension EditProfileViewModel: IntrospectionProviding {
    public var introspectionNode: any IntrospectionNode { Node(viewModel: self) }

    private struct Node: IntrospectionNode {
        let viewModel: EditProfileViewModel
        var name: String { "EditProfile" }
        var state: any Encodable { viewModel.state }
        var actions: [IntrospectionAction] {
            [
                IntrospectionAction("Save", input: NamesInput.self) {
                    viewModel.send(action: .save(firstName: $0.firstName, lastName: $0.lastName))
                },
                IntrospectionAction("EditFavorites") { viewModel.send(action: .editFavorites) },
                IntrospectionAction("Cancel") { viewModel.send(action: .cancel) },
            ]
        }
    }
}

nonisolated struct NamesInput: IntrospectionInput {
    let firstName: String
    let lastName: String
    static let fields = ["firstName", "lastName"]
}
