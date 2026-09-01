import Foundation

/// A 2x2 count of how two indicators co-occurred.
///
/// Every scorer in this package is a pure function of this table, which is why
/// scorers can be swapped without touching the code that walks a history.
public struct ContingencyTable: Sendable, Hashable, CustomStringConvertible {
    /// Both indicators true.
    public let bothTrue: Int
    /// Left true, right false.
    public let leftOnly: Int
    /// Right true, left false.
    public let rightOnly: Int
    /// Both indicators false.
    public let bothFalse: Int

    public init(bothTrue: Int, leftOnly: Int, rightOnly: Int, bothFalse: Int) {
        self.bothTrue = bothTrue
        self.leftOnly = leftOnly
        self.rightOnly = rightOnly
        self.bothFalse = bothFalse
    }

    public init(pairs: [(left: Bool, right: Bool)]) {
        var counts = (tt: 0, tf: 0, ft: 0, ff: 0)
        for pair in pairs {
            switch (pair.left, pair.right) {
            case (true, true): counts.tt += 1
            case (true, false): counts.tf += 1
            case (false, true): counts.ft += 1
            case (false, false): counts.ff += 1
            }
        }
        self.init(
            bothTrue: counts.tt,
            leftOnly: counts.tf,
            rightOnly: counts.ft,
            bothFalse: counts.ff
        )
    }

    /// Items on which both judges produced a usable indicator.
    public var total: Int { bothTrue + leftOnly + rightOnly + bothFalse }

    public var leftTrueCount: Int { bothTrue + leftOnly }

    public var rightTrueCount: Int { bothTrue + rightOnly }

    /// Whether either indicator was constant across the whole sample.
    ///
    /// A judge that said the same thing every time has no variance, and a
    /// correlation with it is undefined rather than zero. Scorers report `nil`
    /// here instead of a fabricated `0.0`, which would read as independence.
    public var hasDegenerateMargin: Bool {
        leftTrueCount == 0 || leftTrueCount == total
            || rightTrueCount == 0 || rightTrueCount == total
    }

    /// Proportion of items the two indicators landed on the same way.
    public var observedAgreement: Double {
        guard total > 0 else { return 0 }
        return Double(bothTrue + bothFalse) / Double(total)
    }

    /// Agreement the two would reach by chance alone, given their base rates.
    public var chanceAgreement: Double {
        guard total > 0 else { return 0 }
        let n = Double(total)
        let leftTrue = Double(leftTrueCount) / n
        let rightTrue = Double(rightTrueCount) / n
        return leftTrue * rightTrue + (1 - leftTrue) * (1 - rightTrue)
    }

    public var description: String {
        "[tt \(bothTrue) tf \(leftOnly) ft \(rightOnly) ff \(bothFalse)]"
    }
}
