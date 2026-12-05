//
//  Destination.swift
//  AppRoot
//

import Account
import Analytics
import ArtistDetails
import Models

/// Where a screen asks the stack to go. The stack turns it into a route through `Screens`.
nonisolated public enum Destination: Equatable, Sendable {
    case album(AlbumModel)
    case albumById(String)
    case artist(id: String)
    case artistOfAlbum(albumId: String)
    case sectionGrid(HomeSection, source: AnalyticsScreen)
    /// "See all" on one of the account's sections.
    case accountSection(AccountSection)
    /// "See all" on one group of an artist's discography.
    case artistSection(ArtistSection)
}
