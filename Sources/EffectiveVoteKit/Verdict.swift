import Foundation

/// What one judge said about one item.
///
/// `abstain` is a first-class case rather than a missing key because the two are
/// not the same event: a judge that declined to answer was present and produced
/// no vote, and a judge that was never asked has no bearing on the item at all.
/// Only `affirm` and `deny` count toward a decision margin.
public enum Verdict: String, Sendable, Hashable, Codable, CaseIterable {
    case affirm
    case deny
    case abstain

    /// Whether this verdict moves the panel's tally. Abstentions do not.
    public var isCast: Bool { self != .abstain }

    /// The verdict as a yes/no indicator, or `nil` for an abstention.
    public var indicator: Bool? {
        switch self {
        case .affirm: return true
        case .deny: return false
        case .abstain: return nil
        }
    }

    public var symbol: String {
        switch self {
        case .affirm: return "+"
        case .deny: return "-"
        case .abstain: return "."
        }
    }
}
