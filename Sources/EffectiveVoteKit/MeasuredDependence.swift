import Foundation

/// A dependence strength that was measured rather than asserted.
///
/// This is the hand-off to a declared-dependence graph. A caller that wrote down
/// "these two judges share a retriever, call it 0.6" can now put that number
/// beside what the pair actually did, and the two are kept as separate fields
/// rather than reconciled: a declaration is a claim about a mechanism and a
/// measurement is a claim about an outcome, and one does not overwrite the other.
public struct MeasuredDependence: Sendable, Hashable {
    public let pair: JudgePair
    public let strength: Double
    public let sampleSize: Int
    public let interval: ClosedRange<Double>?
    public let basis: CorrelationBasis
    public let stratum: MarginStratum

    public init(
        pair: JudgePair,
        strength: Double,
        sampleSize: Int,
        interval: ClosedRange<Double>?,
        basis: CorrelationBasis,
        stratum: MarginStratum
    ) {
        self.pair = pair
        self.strength = strength
        self.sampleSize = sampleSize
        self.interval = interval
        self.basis = basis
        self.stratum = stratum
    }

    public var summary: String {
        String(format: "%@ measured %.4f on %d %@ items", "\(pair)", strength, sampleSize, stratum.rawValue)
    }
}

/// One declared strength held against its measurement.
public struct DependenceDiscrepancy: Sendable, Hashable {
    public let pair: JudgePair
    public let declared: Double
    public let measured: MeasuredDependence

    public init(pair: JudgePair, declared: Double, measured: MeasuredDependence) {
        self.pair = pair
        self.declared = declared
        self.measured = measured
    }

    /// Measurement minus declaration. Positive means the pair behaved as more
    /// entangled than anyone wrote down.
    public var excess: Double { measured.strength - declared }

    /// Whether the declared value falls inside the measured interval.
    ///
    /// `nil` when there is no interval, which is not the same as `false`: an
    /// unbounded measurement has not contradicted a declaration, it has failed
    /// to test it.
    public var declarationIsConsistent: Bool? {
        measured.interval.map { $0.contains(declared) }
    }

    public var summary: String {
        let head = String(format: "%@ declared %.4f, measured %.4f", "\(pair)", declared, measured.strength)
        switch declarationIsConsistent {
        case .some(true): return head + " - consistent with the interval"
        case .some(false): return head + " - outside the interval"
        case .none: return head + " - untested: the measurement has no interval"
        }
    }
}

public extension EffectiveVoteEstimate {
    /// Every pair that produced a coefficient, as portable dependence edges.
    func measuredDependencies() -> [MeasuredDependence] {
        measuredAssociations.compactMap { association in
            association.coefficient.map { value in
                MeasuredDependence(
                    pair: association.pair,
                    strength: value,
                    sampleSize: association.sampleSize,
                    interval: association.interval,
                    basis: association.basis,
                    stratum: stratum
                )
            }
        }
    }

    /// Holds a table of declared strengths against what was measured.
    ///
    /// Pairs with no declaration are skipped rather than defaulted to zero: an
    /// absent declaration means nobody made a claim, and scoring it as "declared
    /// independent" would manufacture a discrepancy out of a silence.
    func discrepancies(against declared: [JudgePair: Double]) -> [DependenceDiscrepancy] {
        measuredDependencies().compactMap { measurement in
            declared[measurement.pair].map {
                DependenceDiscrepancy(pair: measurement.pair, declared: $0, measured: measurement)
            }
        }
    }
}
