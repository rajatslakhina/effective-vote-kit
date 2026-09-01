import Foundation

/// How many independent votes a panel was measured to be carrying.
///
/// The arithmetic is the standard design effect, `k / (1 + (k - 1) * rho)`, on
/// the mean measured pairwise correlation. Nine judges at a mean correlation of
/// 0.44 come out near two, which is the result this package was built to let a
/// caller reproduce on its own panel instead of taking on faith.
public struct EffectiveVoteEstimate: Sendable, Hashable {
    public let stratum: MarginStratum
    public let basis: CorrelationBasis
    public let scorerName: String
    /// Judges seen anywhere in the stratum, whether or not they could be paired.
    public let nominalJudges: Int
    /// Items in this stratum.
    public let observationCount: Int
    public let associations: [PairwiseAssociation]

    public init(
        stratum: MarginStratum,
        basis: CorrelationBasis,
        scorerName: String,
        nominalJudges: Int,
        observationCount: Int,
        associations: [PairwiseAssociation]
    ) {
        self.stratum = stratum
        self.basis = basis
        self.scorerName = scorerName
        self.nominalJudges = nominalJudges
        self.observationCount = observationCount
        self.associations = associations
    }

    public var measuredAssociations: [PairwiseAssociation] {
        associations.filter(\.isMeasured)
    }

    /// Pairs that could not be measured at all, with the reason attached.
    public var unmeasurablePairs: [PairwiseAssociation] {
        associations.filter { !$0.isMeasured }
    }

    /// The mean pairwise correlation, over the measured pairs only.
    ///
    /// When some pairs are unmeasurable this is a mean over a subset, and
    /// `unmeasurablePairs` is how a reader sees which subset.
    public var meanAssociation: Double? {
        let measured = measuredAssociations.compactMap(\.coefficient)
        guard !measured.isEmpty else { return nil }
        return measured.reduce(0, +) / Double(measured.count)
    }

    /// The smallest sample behind any measured pair. The estimate is only as
    /// well-evidenced as its thinnest pair, not as its fattest.
    public var narrowestSample: Int? {
        measuredAssociations.map(\.sampleSize).min()
    }

    /// `true` when the panel measured as better than independent. The design
    /// effect is not extrapolated past that point; see `effectiveVotes`.
    public var isAntiCorrelated: Bool {
        guard let mean = meanAssociation else { return false }
        return mean < 0
    }

    /// Effective votes at the measured mean correlation.
    ///
    /// A mean below zero is floored at zero before the arithmetic, which caps
    /// the result at the nominal count. A panel that disagrees more than chance
    /// would is genuinely useful, but the design effect's behaviour below zero
    /// is an extrapolation, and this package will not publish one.
    public var effectiveVotes: Double? {
        guard nominalJudges >= 2, let mean = meanAssociation else { return nil }
        return EffectiveVoteEstimate.designEffect(judges: nominalJudges, rho: mean)
    }

    /// Effective votes evaluated at the ends of the correlation interval.
    ///
    /// Bounds are averaged across pairs rather than pooled. That is the interval
    /// you would get if every pairwise estimate moved together — and pairs that
    /// share a judge do move together, so it is the conservative choice. Pooling
    /// them as independent would narrow this by a factor nothing here justifies.
    public var interval: ClosedRange<Double>? {
        guard nominalJudges >= 2 else { return nil }
        let intervals = measuredAssociations.compactMap(\.interval)
        guard !intervals.isEmpty, intervals.count == measuredAssociations.count else { return nil }
        let lower = intervals.map(\.lowerBound).reduce(0, +) / Double(intervals.count)
        let upper = intervals.map(\.upperBound).reduce(0, +) / Double(intervals.count)
        // Higher correlation means fewer effective votes, so the bounds swap.
        let atUpperRho = EffectiveVoteEstimate.designEffect(judges: nominalJudges, rho: upper)
        let atLowerRho = EffectiveVoteEstimate.designEffect(judges: nominalJudges, rho: lower)
        return atUpperRho...atLowerRho
    }

    public var intervalWidth: Double? {
        interval.map { $0.upperBound - $0.lowerBound }
    }

    /// How many nominal votes the measured dependence consumed.
    public var lostVotes: Double? {
        effectiveVotes.map { Double(nominalJudges) - $0 }
    }

    static func designEffect(judges: Int, rho: Double) -> Double {
        let floored = max(0, rho)
        return Double(judges) / (1 + Double(judges - 1) * floored)
    }

    public var summary: String {
        guard let effectiveVotes, let mean = meanAssociation else {
            return "\(nominalJudges) judges over \(observationCount) \(stratum.rawValue) items: no estimate"
        }
        let head = String(
            format: "%d judges over %d %@ items: mean %@ %.4f -> %.2f effective votes",
            nominalJudges, observationCount, stratum.rawValue, scorerName, mean, effectiveVotes
        )
        guard let interval else { return head }
        return head + String(format: " [%.2f, %.2f]", interval.lowerBound, interval.upperBound)
    }
}
