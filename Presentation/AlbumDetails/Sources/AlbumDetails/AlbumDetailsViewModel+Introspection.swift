//
//  AlbumDetailsViewModel+Introspection.swift
//  AlbumDetails
//

import IntrospectionKit

extension AlbumDetailsViewModel: IntrospectionProviding {
    public var introspectionNode: any IntrospectionNode { Node(viewModel: self) }

    private struct Node: IntrospectionNode {
        let viewModel: AlbumDetailsViewModel
        var name: String { "AlbumDetails" }
        var state: any Encodable { viewModel.state }
        var actions: [IntrospectionAction] {
            [
                IntrospectionAction("Rate", input: RatingInput.self) { viewModel.send(action: .rate($0.rating)) },
                IntrospectionAction("OpenArtist") { viewModel.send(action: .openArtist) },
                IntrospectionAction("ToggleTracklist", input: ExpandedInput.self) {
                    viewModel.send(action: .toggleTracklist(expanded: $0.expanded))
                },
                IntrospectionAction("Play") { viewModel.send(action: .play) },
                IntrospectionAction("Retry") { viewModel.send(action: .retry) },
            ]
        }
    }
}

nonisolated struct RatingInput: IntrospectionInput {
    let rating: Double
    static let fields = ["rating"]
}

nonisolated struct ExpandedInput: IntrospectionInput {
    let expanded: Bool
    static let fields = ["expanded"]
}
