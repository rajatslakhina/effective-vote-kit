import Foundation

/// A stable name for one voice in a panel.
///
/// Deliberately string-backed and `ExpressibleByStringLiteral` so that a judge
/// identified here can be handed to `SignalDependenceKit`'s `DependenceOrigin`
/// without a translation layer. The two packages answer different questions
/// about the same set of names: that one records what a caller *declared* about
/// a pair, this one measures what the pair actually did.
public struct JudgeIdentity: Sendable, Hashable, Comparable, CustomStringConvertible {
    public let rawValue: String

    public init(_ rawValue: String) {
        self.rawValue = rawValue
    }

    public var description: String { rawValue }

    public static func < (lhs: JudgeIdentity, rhs: JudgeIdentity) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

extension JudgeIdentity: ExpressibleByStringLiteral {
    public init(stringLiteral value: String) {
        self.init(value)
    }
}

/// An unordered pair of judges, normalised so that `(a, b)` and `(b, a)` are the
/// same key. Every pairwise measurement in this package is keyed by one of these.
public struct JudgePair: Sendable, Hashable, Comparable, CustomStringConvertible {
    public let first: JudgeIdentity
    public let second: JudgeIdentity

    /// Orders the two names on construction. `first` is always the lesser.
    public init(_ one: JudgeIdentity, _ other: JudgeIdentity) {
        if one <= other {
            first = one
            second = other
        } else {
            first = other
            second = one
        }
    }

    public var description: String { "\(first) x \(second)" }

    public var isSelfPair: Bool { first == second }

    public static func < (lhs: JudgePair, rhs: JudgePair) -> Bool {
        if lhs.first != rhs.first { return lhs.first < rhs.first }
        return lhs.second < rhs.second
    }
}
