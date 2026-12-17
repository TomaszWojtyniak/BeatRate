import SwiftUI
import Testing
@testable import CoreUI

@MainActor
struct SheetDetentsTests {

    @Test func `a sheet over a regular window is a full form sheet`() {
        #expect(SheetDetents.detents([.medium, .large], presentedFrom: .regular) == [.large])
    }

    @Test(arguments: [UserInterfaceSizeClass.compact, nil])
    func `a sheet over a compact window keeps its own detents`(sizeClass: UserInterfaceSizeClass?) {
        #expect(SheetDetents.detents([.medium, .large], presentedFrom: sizeClass) == [.medium, .large])
    }
}
