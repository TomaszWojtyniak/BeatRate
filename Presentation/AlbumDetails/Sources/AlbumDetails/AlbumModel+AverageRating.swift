//
//  AlbumModel+AverageRating.swift
//  AlbumDetails
//

import Models

public extension AlbumModel {
    /// The listeners' average rating, or nil until someone has rated the album.
    var averageRating: Double? {
        guard let data = firebaseAlbumData, let count = data.ratingCount, count > 0 else { return nil }
        return data.avgRating
    }
}
