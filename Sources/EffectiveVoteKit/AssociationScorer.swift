import Foundation

/// Turns a 2x2 co-occurrence table into a single association coefficient in
/// `[-1, 1]`, or refuses.
///
/// Returning `nil` is a supported answer and means the table cannot support a
/// coefficient at all — not that the coefficient is zero. The difference
/// matters: zero reads as "these two judges are independent", and a constant
/// judge has not demonstrated independence from anything.
public protocol AssociationScorer: Sendable {
    var name: String { get }
    func coefficient(for table: ContingencyTable) -> Double?
}

/// The Pearson correlation between two binary indicators, also called phi.
///
/// This is the coefficient the effective-vote arithmetic assumes, because the
/// design-effect formula is derived for a mean Pearson correlation.
public struct PhiCoefficientScorer: AssociationScorer {
    public let name = "phi"

    public init() {}

    public func coefficient(for table: ContingencyTable) -> Double? {
        guard table.total > 0, !table.hasDegenerateMargin else { return nil }
        let bothTrue = Double(table.bothTrue)
        let leftOnly = Double(table.leftOnly)
        let rightOnly = Double(table.rightOnly)
        let bothFalse = Double(table.bothFalse)
        let numerator = bothTrue * bothFalse - leftOnly * rightOnly
        // Non-degenerate margins mean all four marginal totals are non-zero, so
        // the denominator is strictly positive here and needs no second guard.
        let denominator = sqrt(
            (bothTrue + leftOnly) * (rightOnly + bothFalse)
                * (bothTrue + rightOnly) * (leftOnly + bothFalse)
        )
        return numerator / denominator
    }
}

/// Cohen's kappa: agreement above what the two base rates would produce alone.
///
/// Offered because it is what the LLM-judge literature most often reports, and
/// kept distinct from phi rather than presented as a synonym. It answers
/// "how much do they agree beyond chance", which is close to but not the same
/// as "how much of one is predictable from the other".
public struct CohensKappaScorer: AssociationScorer {
    public let name = "kappa"

    public init() {}

    public func coefficient(for table: ContingencyTable) -> Double? {
        guard table.total > 0, !table.hasDegenerateMargin else { return nil }
        // With both base rates strictly between 0 and 1 - which is what a
        // non-degenerate margin means - chance agreement is strictly below 1.
        let chance = table.chanceAgreement
        return (table.observedAgreement - chance) / (1 - chance)
    }
}
