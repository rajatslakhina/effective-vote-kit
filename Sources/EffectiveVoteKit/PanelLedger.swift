import Foundation

/// Accumulates panel observations across calls and audits them on demand.
///
/// The actor exists because a panel is measured over time from many concurrent
/// decisions, and the history has to stay a single consistent sequence while
/// that is happening. Nothing here is measured until `audit` is called: the
/// ledger records, it does not judge.
public actor PanelLedger {
    private var recorded: [PanelObservation]
    private var seenIdentifiers: Set<String>

    /// Identifiers offered more than once and dropped.
    public private(set) var duplicatesRejected: Int

    public init(_ observations: [PanelObservation] = []) {
        let admitted = PanelLedger.admit(observations, into: [])
        recorded = admitted.kept
        seenIdentifiers = admitted.seen
        duplicatesRejected = admitted.rejected
    }

    /// Records one item. An identifier already present is ignored rather than
    /// duplicated: the same decision counted twice would inflate agreement
    /// between every pair of judges that ruled on it.
    @discardableResult
    public func record(_ observation: PanelObservation) -> Bool {
        record(contentsOf: [observation]) == 1
    }

    /// Records a batch, returning how many were new.
    @discardableResult
    public func record(contentsOf observations: [PanelObservation]) -> Int {
        let admitted = PanelLedger.admit(observations, into: seenIdentifiers)
        recorded.append(contentsOf: admitted.kept)
        seenIdentifiers = admitted.seen
        duplicatesRejected += admitted.rejected
        return admitted.kept.count
    }

    public var history: ObservationHistory { ObservationHistory(recorded) }

    public var count: Int { recorded.count }

    public func audit(using estimator: EffectiveVoteEstimator) -> PanelAudit {
        estimator.audit(history)
    }

    /// The outcome of offering a batch to the ledger.
    private struct Admission {
        let kept: [PanelObservation]
        let seen: Set<String>
        let rejected: Int
    }

    /// Splits a batch into the items whose identifiers are new and the count of
    /// those that were not. Kept `static` so the initialiser can use the same
    /// rule as `record` without reaching into actor-isolated state.
    private static func admit(
        _ observations: [PanelObservation],
        into existing: Set<String>
    ) -> Admission {
        var seen = existing
        var kept: [PanelObservation] = []
        var rejected = 0
        for observation in observations {
            if seen.insert(observation.id).inserted {
                kept.append(observation)
            } else {
                rejected += 1
            }
        }
        return Admission(kept: kept, seen: seen, rejected: rejected)
    }
}
