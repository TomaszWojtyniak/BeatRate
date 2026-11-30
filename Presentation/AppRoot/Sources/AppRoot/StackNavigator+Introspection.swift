//
//  StackNavigator+Introspection.swift
//  AppRoot
//

import IntrospectionKit

extension StackNavigator: IntrospectionProviding {
    public var introspectionNode: any IntrospectionNode { Node(navigator: self) }

    /// Lends goBack to whatever screen is on top; popTo stays a SwiftUI detail.
    private struct Node: IntrospectionNode {
        let navigator: StackNavigator
        var name: String { "Stack" }
        var state: any Encodable { ["depth": navigator.state.path.count] }
        var actions: [IntrospectionAction] {
            [IntrospectionAction("goBack") { navigator.send(action: .goBack) }]
        }
        var child: (any IntrospectionNode)? {
            switch navigator.top {
            case .legacy(let screen): LegacyNode(screen: screen, stack: navigator)
            case .home(let home): home.introspectionNode
            }
        }
    }
}

/// A screen built the old way: its name, what it shows, and the pushes Core can make from
/// an id alone (decision 2 of phase 3) — the same ones a finger makes on the real screen.
private struct LegacyNode: IntrospectionNode {
    let screen: LegacyScreen
    let stack: StackNavigator

    var name: String {
        switch screen.kind {
        case .search: "Search"
        case .account: "Account"
        case .accountGuest: "AccountGuest"
        case .sectionGrid: "SectionGrid"
        case .album, .albumById: "AlbumDetails"
        case .artist, .artistOfAlbum: "ArtistDetails"
        }
    }

    var state: any Encodable {
        switch screen.kind {
        case .search, .account, .accountGuest: [String: String]()
        case .sectionGrid(let section, _): ["section": section.name]
        case .album(let album): ["albumId": album.id]
        case .albumById(let id), .artistOfAlbum(let id): ["albumId": id]
        case .artist(let id): ["artistId": id]
        }
    }

    var actions: [IntrospectionAction] {
        switch screen.kind {
        case .search, .sectionGrid:
            [IntrospectionAction("OpenAlbum", input: AlbumIdInput.self) { stack.send(action: .open(.albumById($0.id))) }]
        case .album(let album):
            [IntrospectionAction("OpenArtist") { stack.send(action: .open(.artistOfAlbum(albumId: album.id))) }]
        case .albumById(let id):
            [IntrospectionAction("OpenArtist") { stack.send(action: .open(.artistOfAlbum(albumId: id))) }]
        case .account, .accountGuest, .artist, .artistOfAlbum:
            []
        }
    }
}

nonisolated struct AlbumIdInput: IntrospectionInput {
    let id: String
    static let fields = ["id"]
}
