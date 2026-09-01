import Foundation

/// Which decisions an estimate was computed over.
///
/// Every number this package publishes carries one of these, because a mean
/// pairwise correlation over an entire corpus and the same statistic over the
/// one-vote-margin subset are not two readings of one quantity. They are two
/// quantities, and only the second one bears on whether adding a judge would
/// have changed an answer.
public enum MarginStratum: String, Sendable, Hashable, Codable, CaseIterable {
    /// Every observation, regardless of how close the decision was.
    case all
    /// Only decisions that came down to a single vote.
    case pivotal
    /// Only decisions with a margin of two or more, plus outright ties.
    case settled

    public func contains(_ observation: PanelObservation) -> Bool {
        switch self {
        case .all: return true
        case .pivotal: return observation.isPivotal
        case .settled: return !observation.isPivotal
        }
    }

    public var summary: String {
        switch self {
        case .all: return "every decision"
        case .pivotal: return "decisions settled by one vote"
        case .settled: return "decisions no single vote could flip"
        }
    }
}
