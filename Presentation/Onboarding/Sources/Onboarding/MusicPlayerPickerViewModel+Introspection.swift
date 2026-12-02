//
//  MusicPlayerPickerViewModel+Introspection.swift
//  Onboarding
//

import IntrospectionKit
import Models

extension MusicPlayerPickerViewModel: IntrospectionProviding {
    public var introspectionNode: any IntrospectionNode { Node(viewModel: self) }

    private struct Node: IntrospectionNode {
        let viewModel: MusicPlayerPickerViewModel
        var name: String { "PlayerPicker" }
        var state: any Encodable { viewModel.state }
        var actions: [IntrospectionAction] {
            [
                IntrospectionAction("Choose", input: PlayerInput.self) { viewModel.send(action: .choose($0.player)) },
                IntrospectionAction("OpenSettings") { viewModel.send(action: .openSettings) },
            ]
        }
    }
}

nonisolated struct PlayerInput: IntrospectionInput {
    let player: MusicPlayer
    static let fields = ["player"]
}
