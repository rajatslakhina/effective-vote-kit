import Foundation

/// An ordered record of items a panel has ruled on.
public struct ObservationHistory: Sendable, Hashable {
    public let observations: [PanelObservation]

    public init(_ observations: [PanelObservation] = []) {
        self.observations = observations
    }

    public var count: Int { observations.count }

    public var isEmpty: Bool { observations.isEmpty }

    /// Every judge that appears anywhere in the history, sorted.
    public var judges: [JudgeIdentity] {
        var seen = Set<JudgeIdentity>()
        for observation in observations {
            seen.formUnion(observation.verdicts.keys)
        }
        return seen.sorted()
    }

    /// Every unordered pair of judges, sorted. This is the set of measurements
    /// an audit has to either make or explain the absence of.
    public var pairs: [JudgePair] {
        let names = judges
        var result: [JudgePair] = []
        for (index, one) in names.enumerated() {
            for other in names[(index + 1)...] {
                result.append(JudgePair(one, other))
            }
        }
        return result
    }

    public var labelledCount: Int {
        observations.filter { ($0.truth?.isCast ?? false) }.count
    }

    public var pivotalCount: Int { observations.filter(\.isPivotal).count }

    public func filtered(to stratum: MarginStratum) -> ObservationHistory {
        ObservationHistory(observations.filter { stratum.contains($0) })
    }

    public func appending(_ observation: PanelObservation) -> ObservationHistory {
        ObservationHistory(observations + [observation])
    }

    /// Items on which both judges produced a usable indicator for this basis.
    ///
    /// Alignment is per item and dropping is silent by design: an item where one
    /// judge abstained tells you nothing about how the two co-vary, and keeping
    /// it as a `false` would invent agreement that was never observed. The count
    /// that survives is carried on every result so the loss is visible.
    public func alignedIndicators(
        for pair: JudgePair,
        basis: CorrelationBasis
    ) -> [(left: Bool, right: Bool)] {
        observations.compactMap { observation in
            guard
                let left = basis.indicator(for: pair.first, in: observation),
                let right = basis.indicator(for: pair.second, in: observation)
            else { return nil }
            return (left, right)
        }
    }

    public func table(for pair: JudgePair, basis: CorrelationBasis) -> ContingencyTable {
        ContingencyTable(pairs: alignedIndicators(for: pair, basis: basis))
    }
}
