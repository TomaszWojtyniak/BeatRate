//
//  ArtistSection.swift
//  ArtistDetails
//

import Models

/// One group of an artist's discography. The kind is a meaning: the view names it.
nonisolated public struct ArtistSection: Encodable, Equatable, Sendable {
    public enum Kind: String, Codable, CaseIterable, Sendable {
        case latestRelease, albums, singles

        /// The section name analytics has always recorded.
        public var analyticsName: String {
            switch self {
            case .latestRelease: "Latest Release"
            case .albums: "Albums"
            case .singles: "Singles & EPs"
            }
        }
    }

    public let kind: Kind
    public let albums: [AlbumModel]

    public init(kind: Kind, albums: [AlbumModel]) {
        self.kind = kind
        self.albums = albums
    }
}
