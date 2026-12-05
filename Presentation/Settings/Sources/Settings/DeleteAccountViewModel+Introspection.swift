//
//  DeleteAccountViewModel+Introspection.swift
//  Settings
//

import CoreApp
import FirebaseService
import IntrospectionKit

extension DeleteAccountViewModel: IntrospectionProviding {
    public var introspectionNode: any IntrospectionNode { Node(viewModel: self) }

    private struct Node: IntrospectionNode {
        let viewModel: DeleteAccountViewModel
        var name: String { "DeleteAccount" }
        var state: any Encodable { viewModel.state }
        var actions: [IntrospectionAction] {
            [
                IntrospectionAction("AppleSheetOpened") { viewModel.send(action: .appleSheetOpened) },
                // The CLI's fake auth accepts this credential; a real Firebase refuses it (decision 1).
                IntrospectionAction("Reauthenticated") { viewModel.send(action: .reauthenticated(.cliTest)) },
                IntrospectionAction("ReauthFailed", input: ReauthFailedInput.self) {
                    viewModel.send(action: .reauthFailed($0.failure))
                },
                IntrospectionAction("Cancel") { viewModel.send(action: .cancel) },
            ]
        }
    }
}

nonisolated struct ReauthFailedInput: IntrospectionInput {
    let failure: SignInFailure
    static let fields = ["failure"]
}
