import Testing
@testable import CoreUI

@MainActor
struct AppTextStyleTests {

    @Test func `every role has its own font`() {
        #expect(Set(AppTextStyle.allCases.map(\.font)).count == AppTextStyle.allCases.count)
    }

    @Test(arguments: AppTextStyle.allCases)
    func `only supporting text is secondary`(style: AppTextStyle) {
        #expect(style.isSecondary == [.detail, .caption].contains(style))
    }

    @Test(arguments: [(8.0, "8"), (7.26, "7")])
    func `a rating always shows one decimal`(rating: Double, whole: String) {
        #expect(rating.score.hasPrefix(whole))
        #expect(rating.score.count == 3)
    }
}
