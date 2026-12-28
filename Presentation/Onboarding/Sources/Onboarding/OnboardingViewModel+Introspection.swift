//
//  OnboardingViewModel+Introspection.swift
//  Onboarding
//

import IntrospectionKit
import Models

extension OnboardingViewModel: IntrospectionProviding {
    public var introspectionNode: any IntrospectionNode { Node(viewModel: self) }

    /// Below it: the sign-in of the last step.
    private struct Node: IntrospectionNode {
        let viewModel: OnboardingViewModel
        var name: String { "Onboarding" }
        var state: any Encodable { viewModel.state }
        var child: (any IntrospectionNode)? { viewModel.login?.introspectionNode }
        var actions: [IntrospectionAction] {
            [
                IntrospectionAction("Start") { viewModel.send(action: .start) },
                IntrospectionAction("HaveAccount") { viewModel.send(action: .signIn) },
                IntrospectionAction("Back") { viewModel.send(action: .back) },
                IntrospectionAction("ChoosePlayer", input: PlayerInput.self) { viewModel.send(action: .choosePlayer($0.player)) },
                IntrospectionAction("Connect") { viewModel.send(action: .connect) },
                IntrospectionAction("ContinueWithoutHistory") { viewModel.send(action: .continueWithoutHistory) },
                IntrospectionAction("ContinueWithoutMusic") { viewModel.send(action: .continueWithoutMusic) },
                IntrospectionAction("OpenSettings") { viewModel.send(action: .openSettings) },
                IntrospectionAction("ToggleAlbum", input: AlbumInput.self) { viewModel.send(action: .toggleAlbum(id: $0.id)) },
                IntrospectionAction("Query", input: QueryInput.self) { viewModel.send(action: .query($0.text)) },
                IntrospectionAction("RateAlbums") { viewModel.send(action: .rateAlbums) },
                IntrospectionAction("SkipAlbums") { viewModel.send(action: .skipAlbums) },
                IntrospectionAction("Rate", input: RatingInput.self) { viewModel.send(action: .rate($0.rating)) },
                IntrospectionAction("Next") { viewModel.send(action: .next) },
                IntrospectionAction("SkipAlbum") { viewModel.send(action: .skipAlbum) },
            ]
        }
    }
}

nonisolated struct AlbumInput: IntrospectionInput {
    let id: String
    static let fields = ["id"]
}

nonisolated struct QueryInput: IntrospectionInput {
    let text: String
    static let fields = ["text"]
}

nonisolated struct RatingInput: IntrospectionInput {
    let rating: Double
    static let fields = ["rating"]
}
