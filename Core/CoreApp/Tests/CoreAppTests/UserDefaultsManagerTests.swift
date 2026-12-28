import Foundation
import Models
import Testing
@testable import CoreApp

struct UserDefaultsManagerTests {
    @Test func `unknown stored player reads as nil`() {
        let storage = UserDefaults.isolated()
        storage.set("tidal", forKey: "mainMusicPlayer.u1")

        #expect(UserDefaultsManager(defaults: storage).mainMusicPlayer(for: "u1") == nil)
    }

    @Test func `the onboarding stays finished`() {
        let storage = UserDefaults.isolated()
        #expect(!UserDefaultsManager(defaults: storage).hasFinishedOnboarding)

        UserDefaultsManager(defaults: storage).hasFinishedOnboarding = true

        #expect(UserDefaultsManager(defaults: storage).hasFinishedOnboarding)
    }

    @Test func `guest ratings survive a relaunch and unreadable ones read as none`() {
        let storage = UserDefaults.isolated()
        let album = AppleMusicAlbumData(id: "a", title: "T", artist: "A", coverUrl: nil, releaseDate: nil, genre: nil)
        #expect(UserDefaultsManager(defaults: storage).guestRatings.isEmpty)

        UserDefaultsManager(defaults: storage).guestRatings = [GuestRating(album: album, rating: 7.5)]
        #expect(UserDefaultsManager(defaults: storage).guestRatings == [GuestRating(album: album, rating: 7.5)])

        storage.set(Data("?".utf8), forKey: "guestRatings")
        #expect(UserDefaultsManager(defaults: storage).guestRatings.isEmpty)
    }
}
