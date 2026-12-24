import SwiftUI
import Testing
@testable import CoreUI

@MainActor
struct SheetDetentsTests {

    @Test func `a sheet over a regular window is a full form sheet`() {
        #expect(SheetDetents.detents([.medium, .large], overRegularWidth: true) == [.large])
    }

    @Test func `a sheet over a compact window keeps its own detents`() {
        #expect(SheetDetents.detents([.medium, .large], overRegularWidth: false) == [.medium, .large])
    }
}
