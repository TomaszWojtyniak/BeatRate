import Testing
@testable import AlbumDetails

@MainActor
struct RatingScaleTests {

    @Test(arguments: [(0.0, true), (0.5, true), (10, true), (7.3, false), (-0.5, false), (10.5, false)])
    func `a rating is zero to ten in half steps`(rating: Double, isValid: Bool) {
        #expect(RatingScale.isValid(rating) == isValid)
    }

    @Test(arguments: [
        (0.0, 7.0 as Double?, RatingVerdict.notRated),
        (8, nil, .noAverage),
        (8, 8.04, .same),
        (8.5, 8, .above(0.5)),
        (6, 7.26, .below(1.3)),
    ])
    func `the verdict is the gap between the two numbers as shown`(rating: Double, average: Double?, verdict: RatingVerdict) {
        #expect(RatingVerdict(rating: rating, average: average) == verdict)
    }
}
