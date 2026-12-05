//
//  AccountSection.swift
//  Account
//

import Models

/// One group of albums on the account screen. The kind is a meaning: the view names it.
nonisolated public struct AccountSection: Encodable, Equatable, Sendable {
    public enum Kind: String, Codable, CaseIterable, Sendable {
        case favorites, recentlyListened, ratings

        /// The section name analytics has always recorded. A favorite's tap goes by its own
        /// source and logs no section.
        public var analyticsName: String {
            switch self {
            case .favorites: "Favorites"
            case .recentlyListened: "Recently Listened"
            case .ratings: "Ratings"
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
