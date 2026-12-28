//
//  RatingScale.swift
//  AlbumDetails
//

/// The 0…10 scale in half steps; 0 means not rated.
public enum RatingScale {
    public static let maximum = 10.0
    public static let step = 0.5

    /// A value the slider can show. Anything else from `nc` is ignored.
    public static func isValid(_ rating: Double) -> Bool {
        (0...maximum).contains(rating) && (rating / step).rounded() == rating / step
    }
}

/// How the user's rating compares with the listeners' average.
public enum RatingVerdict: Equatable {
    case notRated
    /// Unknown, not zero: nobody has rated the album, or it came without its average.
    case noAverage
    case same
    case above(Double)
    case below(Double)

    public init(rating: Double, average: Double?) {
        guard rating > 0 else { self = .notRated; return }
        guard let average else { self = .noAverage; return }
        // The gap between the two numbers as they are shown, with one decimal.
        let gap = ((rating - average) * 10).rounded() / 10
        self = gap == 0 ? .same : gap > 0 ? .above(gap) : .below(-gap)
    }
}
