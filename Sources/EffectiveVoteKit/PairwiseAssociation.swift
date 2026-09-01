import Foundation

/// What one pair of judges was measured to do, and on how much evidence.
public struct PairwiseAssociation: Sendable, Hashable {
    public let pair: JudgePair
    public let basis: CorrelationBasis
    public let scorerName: String
    public let table: ContingencyTable
    /// The measured coefficient, or `nil` when the table could not support one.
    public let coefficient: Double?
    /// A 95% interval on the coefficient, or `nil` when the sample is too small
    /// or the coefficient itself is absent.
    public let interval: ClosedRange<Double>?

    public init(
        pair: JudgePair,
        basis: CorrelationBasis,
        scorerName: String,
        table: ContingencyTable,
        coefficient: Double?,
        interval: ClosedRange<Double>?
    ) {
        self.pair = pair
        self.basis = basis
        self.scorerName = scorerName
        self.table = table
        self.coefficient = coefficient
        self.interval = interval
    }

    /// Items on which both judges spoke to this basis.
    public var sampleSize: Int { table.total }

    public var isMeasured: Bool { coefficient != nil }

    /// How wide the interval is, or `nil` when there is none. This is the number
    /// a power policy reads.
    public var intervalWidth: Double? {
        interval.map { $0.upperBound - $0.lowerBound }
    }

    /// Why no coefficient was produced. `nil` when one was.
    public var unmeasurableReason: String? {
        coefficient == nil ? PairwiseAssociation.reason(for: table) : nil
    }

    static func reason(for table: ContingencyTable) -> String {
        if table.total == 0 {
            return "no item had a usable indicator from both judges"
        }
        if table.hasDegenerateMargin {
            return "one judge never varied across \(table.total) items, "
                + "so the coefficient is undefined rather than zero"
        }
        return "the scorer returned no coefficient for a table that could have carried one"
    }

    public var summary: String {
        guard let coefficient else {
            return "\(pair): unmeasurable - \(PairwiseAssociation.reason(for: table))"
        }
        let base = String(format: "%@: %@ %.4f on %d items", "\(pair)", scorerName, coefficient, sampleSize)
        guard let interval else {
            return base + " (no interval; needs \(FisherInterval.minimumSample) items)"
        }
        return base + String(format: " [%.4f, %.4f]", interval.lowerBound, interval.upperBound)
    }
}
