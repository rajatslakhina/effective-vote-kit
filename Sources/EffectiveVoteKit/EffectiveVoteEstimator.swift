import Foundation

/// Walks a history and measures a panel.
///
/// Everything that could be argued about is injected: which coefficient, what it
/// is measured between, and what counts as enough evidence.
public struct EffectiveVoteEstimator: Sendable {
    public let scorer: any AssociationScorer
    public let basis: CorrelationBasis
    public let policy: any PowerPolicy

    public init(
        scorer: any AssociationScorer = PhiCoefficientScorer(),
        basis: CorrelationBasis = .errorAgreement,
        policy: any PowerPolicy = IntervalWidthPolicy()
    ) {
        self.scorer = scorer
        self.basis = basis
        self.policy = policy
    }

    /// Measures one pair over one history.
    public func associate(_ pair: JudgePair, in history: ObservationHistory) -> PairwiseAssociation {
        let table = history.table(for: pair, basis: basis)
        let coefficient = scorer.coefficient(for: table)
        let interval = coefficient.flatMap {
            FisherInterval.interval(r: $0, sampleSize: table.total)
        }
        return PairwiseAssociation(
            pair: pair,
            basis: basis,
            scorerName: scorer.name,
            table: table,
            coefficient: coefficient,
            interval: interval
        )
    }

    /// Measures every pair over one stratum, without applying the policy.
    public func estimate(
        _ history: ObservationHistory,
        stratum: MarginStratum
    ) -> EffectiveVoteEstimate {
        let slice = history.filtered(to: stratum)
        // Judges come from the whole history, not the slice: a judge that
        // abstained on every pivotal item is still nominally on the panel, and
        // hiding it would flatter the effective-vote count.
        let names = history.judges
        let associations = history.pairs.map { associate($0, in: slice) }
        return EffectiveVoteEstimate(
            stratum: stratum,
            basis: basis,
            scorerName: scorer.name,
            nominalJudges: names.count,
            observationCount: slice.count,
            associations: associations
        )
    }

    /// Measures one stratum and applies the policy to it.
    public func outcome(
        _ history: ObservationHistory,
        stratum: MarginStratum
    ) -> EstimationOutcome {
        let estimate = estimate(history, stratum: stratum)
        switch policy.evaluate(estimate) {
        case .sufficient:
            return .estimated(estimate)
        case let .insufficient(ground):
            return .refused(
                EstimationRefusal(
                    ground: ground,
                    policyName: policy.name,
                    policyRationale: policy.rationale,
                    withheld: estimate
                )
            )
        }
    }

    /// The full audit: the corpus and the pivotal subset, kept apart.
    public func audit(_ history: ObservationHistory) -> PanelAudit {
        PanelAudit(
            basis: basis,
            scorerName: scorer.name,
            policyName: policy.name,
            overall: outcome(history, stratum: .all),
            pivotal: outcome(history, stratum: .pivotal),
            totalObservations: history.count,
            labelledObservations: history.labelledCount
        )
    }
}
