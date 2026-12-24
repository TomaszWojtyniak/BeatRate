import Models
import Testing
@testable import AlbumDetails

@MainActor
struct AlbumAverageRatingTests {

    @Test func `an album nobody has rated has no average`() {
        #expect(Fixture.album().averageRating == nil)
    }

    @Test func `an album with ratings reads its average`() {
        #expect(Fixture.album(avgRating: 7.5).averageRating == 7.5)
    }

    @Test func `an average left over with no ratings counted is not shown`() {
        let album = AlbumModel(
            id: "a",
            appleMusicAlbumData: Fixture.album().appleMusicAlbumData,
            firebaseAlbumData: FirebaseAlbumData(artist: nil, avgRating: 6, createdAt: nil, ratingCount: 0, title: nil)
        )

        #expect(album.averageRating == nil)
    }
}
