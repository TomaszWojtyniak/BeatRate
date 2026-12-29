//
//  GuestRating.swift
//  Models
//

/// A rating given before the user had an account. It waits on the device, with its album,
/// until they sign in.
public struct GuestRating: Codable, Sendable, Equatable {
    public let album: AppleMusicAlbumData
    public let rating: Double

    public init(album: AppleMusicAlbumData, rating: Double) {
        self.album = album
        self.rating = rating
    }
}
