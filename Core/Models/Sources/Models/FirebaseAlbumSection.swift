//
//  FirebaseAlbumSection.swift
//  Models
//
//  Created by Tomasz Wojtyniak on 29/07/2025.
//

import Foundation

public struct FirebaseAlbumSection: Codable, Identifiable, Sendable {
    public let id: String
    public let name: String
    /// Optional Polish title, `name_pl` in Firebase.
    public let namePL: String?
    public let albums: [String]
    public let isActive: Bool

    enum CodingKeys: String, CodingKey {
        case id, name, albums, isActive
        case namePL = "name_pl"
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        albums = try Self.albums(in: container)
        isActive = try container.decode(Bool.self, forKey: .isActive)
        // Typed by hand in the Firebase console, which stores a title like "2024"
        // as a number. A bad value costs only this field — failing here would fail
        // the whole sections decode and blank Home for everyone.
        namePL = try? container.decodeIfPresent(String.self, forKey: .namePL)
    }

    /// Deleting single albums in the Firebase console leaves gaps: the list then comes back
    /// with nulls, or as an object keyed by position. Neither may blank Home for everyone.
    private static func albums(in container: KeyedDecodingContainer<CodingKeys>) throws -> [String] {
        if let byPosition = try? container.decode([String: String].self, forKey: .albums) {
            return byPosition.sorted { (Int($0.key) ?? .max) < (Int($1.key) ?? .max) }.map(\.value)
        }
        return try container.decode([String?].self, forKey: .albums).compactMap(\.self)
    }

    public init(id: String, name: String, namePL: String? = nil, albums: [String], isActive: Bool) {
        self.id = id
        self.name = name
        self.namePL = namePL
        self.albums = albums
        self.isActive = isActive
    }
}
