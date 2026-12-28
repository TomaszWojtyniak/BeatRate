import SwiftUI
import Testing
@testable import CoreUI

@MainActor
struct CoverZoomTests {
    private let taps = CoverTaps(Namespace().wrappedValue)

    @Test func `a page grows out of the cover tapped to open it, and keeps it`() {
        let zoom = CoverZoom<String>(taps)
        taps.last = "home-1"

        #expect(zoom.source(of: "album", in: ["album"]) == "home-1")
        #expect(zoom.source(of: "album", in: []) == "home-1")
    }

    @Test func `a page opened from a row never takes the next cover's tap`() {
        let zoom = CoverZoom<String>(taps)
        #expect(zoom.source(of: "artist", in: ["artist"]) == nil)
        taps.last = "singles-1"

        #expect(zoom.source(of: "artist", in: ["artist", "album"]) == nil)
        #expect(zoom.source(of: "album", in: ["artist", "album"]) == "singles-1")
    }

    @Test func `closed pages are forgotten once another opens`() {
        let zoom = CoverZoom<String>(taps)
        taps.last = "home-1"
        _ = zoom.source(of: "first", in: ["first"])
        _ = zoom.source(of: "second", in: ["second"])

        #expect(zoom.source(of: "first", in: ["first"]) == nil)
    }
}
