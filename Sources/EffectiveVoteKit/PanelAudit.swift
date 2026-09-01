import Foundation

/// The result of measuring a panel: one outcome per margin stratum.
///
/// **There is deliberately no single `effectiveVotes` property on this type, and
/// there will not be one.** The whole corpus and the one-vote-margin subset are
/// different populations, and the number that answers "is my panel as
/// independent as it looks" is not the number that answers "would another judge
/// have changed an answer". Collapsing them into one figure is the specific
/// mistake this package exists to make hard: an aggregate that improves while
/// every flippable decision stays exactly as correlated as it was reads as
/// progress and is not.
public struct PanelAudit: Sendable, Hashable {
    public let basis: CorrelationBasis
    public let scorerName: String
    public let policyName: String
    /// Outcome over every decision in the history.
    public let overall: EstimationOutcome
    /// Outcome over decisions that came down to a single vote.
    public let pivotal: EstimationOutcome
    /// Items in the whole history, before any stratum filter.
    public let totalObservations: Int
    /// Items carrying a usable label.
    public let labelledObservations: Int

    public init(
        basis: CorrelationBasis,
        scorerName: String,
        policyName: String,
        overall: EstimationOutcome,
        pivotal: EstimationOutcome,
        totalObservations: Int,
        labelledObservations: Int
    ) {
        self.basis = basis
        self.scorerName = scorerName
        self.policyName = policyName
        self.overall = overall
        self.pivotal = pivotal
        self.totalObservations = totalObservations
        self.labelledObservations = labelledObservations
    }

    /// Share of decisions a single vote could have flipped.
    public var pivotalShare: Double {
        guard totalObservations > 0 else { return 0 }
        return Double(pivotal.underlying.observationCount) / Double(totalObservations)
    }

    /// Effective votes overall minus effective votes on the pivotal subset, and
    /// only when *both* were published.
    ///
    /// `nil` when either side was refused, because subtracting a published
    /// number from a withheld one produces a figure with no interpretation.
    /// Read the sign through ``comparison`` rather than directly: the two strata
    /// are not exchangeable, and the difference has a built-in direction.
    public var pivotalPenalty: Double? {
        guard
            let overallVotes = overall.publishedEffectiveVotes,
            let pivotalVotes = pivotal.publishedEffectiveVotes
        else { return nil }
        return overallVotes - pivotalVotes
    }

    /// The one-sided reading of ``pivotalPenalty``.
    ///
    /// Selecting on a one-vote margin conditions on a near-function of the votes
    /// being correlated, which drags the measured correlation down on its own.
    /// So only one direction of difference is informative, and this is where
    /// that is enforced instead of left to the reader.
    public var comparison: StratumComparison {
        guard let penalty = pivotalPenalty else {
            let side = overall.publishedEffectiveVotes == nil ? "overall" : "pivotal"
            return .notComputable(reason: "the \(side) estimate was refused")
        }
        return penalty > 0
            ? .dependenceSurvivesSelection(delta: penalty)
            : .withinSelectionEffect(delta: penalty)
    }

    /// `true` only when the pivotal subset is more entangled than the corpus by
    /// an amount selection cannot explain away.
    public var isWorseWhereItMatters: Bool { comparison.isFinding }

    public var lines: [String] {
        var out = [
            "basis: \(basis.summary) (\(basis.rawValue)), scorer: \(scorerName), policy: \(policyName)",
            "history: \(totalObservations) items, \(labelledObservations) labelled, "
                + "\(pivotal.underlying.observationCount) pivotal",
            "overall  -> \(overall.summary)",
            "pivotal  -> \(pivotal.summary)"
        ]
        out.append("compare  -> \(comparison.summary)")
        return out
    }
}
