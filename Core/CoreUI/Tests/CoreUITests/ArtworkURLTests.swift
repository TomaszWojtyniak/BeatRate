import Foundation
import Testing
@testable import CoreUI

@MainActor
struct ArtworkURLTests {

    @Test func `apple music artwork is asked for in the size it is drawn at`() throws {
        let url = try #require(URL(string: "https://is1.mzstatic.com/image/thumb/a/12x34.jpg/300x300bb.jpg"))

        #expect(url.artwork(side: 1200).absoluteString == "https://is1.mzstatic.com/image/thumb/a/12x34.jpg/1200x1200bb.jpg")
    }

    @Test(arguments: ["https://example.com/300x300bb.jpg", "https://is1.mzstatic.com/image/cover.jpg", "musicKit://artwork/300x300"])
    func `any other address stays as it is`(address: String) throws {
        let url = try #require(URL(string: address))

        #expect(url.artwork(side: 1200) == url)
    }
}
