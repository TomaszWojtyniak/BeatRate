import Foundation
import Testing
@testable import Models

@MainActor
struct HomeSectionTests {

    @Test(arguments: [
        ("pl", "Nowe" as String?, "Nowe"),
        ("en", "Nowe", "New"),
        (nil, "Nowe", "New"),
        ("pl", "", "New"),
        ("pl", nil, "New"),
    ] as [(String?, String?, String)])
    func `polish title is shown only in polish when one exists`(language: String?, namePL: String?, expected: String) {
        let section = HomeSection(name: "New", namePL: namePL, albums: [])

        #expect(section.title(for: language) == expected)
    }

    @Test func `shown title follows the app language`() {
        let section = HomeSection(name: "New", namePL: "Nowe", albums: [])

        #expect(section.sectionName == section.title(for: Bundle.main.preferredLocalizations.first))
    }

    @Test func `analytics name defaults to the base title`() {
        #expect(HomeSection(name: "New", albums: []).analyticsName == "New")
        #expect(HomeSection(name: "Nowe", analyticsName: "New", albums: []).analyticsName == "New")
    }

    // A new id on every load made Home rebuild its shelves and lose their scroll position.
    @Test func `a section loaded again keeps its identity whatever its albums`() {
        let before = HomeSection(name: "New", namePL: "Nowe", albums: [])
        let after = HomeSection(name: "New", namePL: "Nowe", albums: [.albumPlaceholder])

        #expect(before.id == after.id)
        #expect(before.id != HomeSection(name: "Popular", albums: []).id)
    }
}
