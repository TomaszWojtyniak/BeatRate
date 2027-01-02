import Foundation
import Testing
@testable import Models

@MainActor
struct CachedHistoryTests {

    @Test func `history round trips in order`() throws {
        let albums = ["b", "a"].map { ModelsFixture.album(id: $0) }
        let history = CachedHistory(player: "spotify", userId: nil, loadedAt: .now, albumsData: try JSONEncoder().encode(albums))

        #expect(history.albums == albums)
    }

    @Test func `undecodable blob reads as nil`() {
        let history = CachedHistory(player: "spotify", userId: nil, loadedAt: .now, albumsData: ModelsFixture.undecodableBlob)

        #expect(history.albums == nil)
    }
}
