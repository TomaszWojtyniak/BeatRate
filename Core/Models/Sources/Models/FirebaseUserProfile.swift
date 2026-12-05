//
//  FirebaseUserProfile.swift
//  Models
//
//  Created by Tomasz Wojtyniak on 11/11/2025.
//

import Foundation

public struct FirebaseUserProfile: Codable, Sendable, Equatable {
    public let email: String?
    public let firstName: String?
    public let lastName: String?
    public let hasAppleMusicSubscription: Bool?
    public let hasSpotifyConnection: Bool?
    public let hasSpotifyPremium: Bool?
    public let mainMusicPlayer: String?

    public init(email: String?,
                firstName: String?,
                lastName: String?,
                hasAppleMusicSubscription: Bool? = nil,
                hasSpotifyConnection: Bool? = nil,
                hasSpotifyPremium: Bool? = nil,
                mainMusicPlayer: String? = nil
    ) {
        self.email = email
        self.firstName = firstName
        self.lastName = lastName
        self.hasAppleMusicSubscription = hasAppleMusicSubscription
        self.hasSpotifyConnection = hasSpotifyConnection
        self.hasSpotifyPremium = hasSpotifyPremium
        self.mainMusicPlayer = mainMusicPlayer
    }
}
