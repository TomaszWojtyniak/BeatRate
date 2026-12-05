//
//  LoginPromptViewModel+Introspection.swift
//  Login
//

import CoreApp
import FirebaseService
import IntrospectionKit

extension LoginPromptViewModel: IntrospectionProviding {
    public var introspectionNode: any IntrospectionNode { Node(viewModel: self) }

    private struct Node: IntrospectionNode {
        let viewModel: LoginPromptViewModel
        var name: String { "LoginPrompt" }
        var state: any Encodable { viewModel.state }
        var actions: [IntrospectionAction] {
            [
                // The Apple sheet cannot open without a screen: the CLI signs in with the test credential.
                IntrospectionAction("SignIn") { viewModel.send(action: .signIn(AppleSignInCredential.cliTest)) },
                IntrospectionAction("AppleSheetOpened") { viewModel.send(action: .appleSheetOpened) },
                IntrospectionAction("SheetFailed", input: FailureInput.self) { viewModel.send(action: .sheetFailed($0.failure)) },
                IntrospectionAction("DismissFailure") { viewModel.send(action: .dismissFailure) },
                IntrospectionAction("MaybeLater") { viewModel.send(action: .maybeLater) },
            ]
        }
    }
}

nonisolated struct FailureInput: IntrospectionInput {
    let failure: SignInFailure
    static let fields = ["failure"]
}
