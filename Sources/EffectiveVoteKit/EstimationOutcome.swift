import Foundation

/// A refusal to publish an estimate, carrying the estimate it declined to
/// publish.
///
/// The withheld figure travels with the refusal on purpose. A caller told only
/// "not enough data" cannot tell a panel that is probably fine from one that is
/// probably collapsed, and the difference is exactly what it needs in order to
/// decide whether collecting more items is worth it.
public struct EstimationRefusal: Sendable, Hashable {
    public let ground: RefusalGround
    public let policyName: String
    public let policyRationale: String
    /// What the arithmetic produced before the policy stopped it.
    public let withheld: EffectiveVoteEstimate

    public init(
        ground: RefusalGround,
        policyName: String,
        policyRationale: String,
        withheld: EffectiveVoteEstimate
    ) {
        self.ground = ground
        self.policyName = policyName
        self.policyRationale = policyRationale
        self.withheld = withheld
    }

    /// The unpublished point estimate, if the arithmetic reached one.
    public var withheldEffectiveVotes: Double? { withheld.effectiveVotes }

    public var summary: String {
        var line = "refused (\(policyName)): \(ground.detail)"
        if let votes = withheldEffectiveVotes {
            line += String(format: "; the withheld figure was %.2f effective votes", votes)
        } else {
            line += "; no figure was reached"
        }
        return line
    }
}

/// Either a published estimate or a refusal that explains itself.
public enum EstimationOutcome: Sendable, Hashable {
    case estimated(EffectiveVoteEstimate)
    case refused(EstimationRefusal)

    public var estimate: EffectiveVoteEstimate? {
        guard case let .estimated(value) = self else { return nil }
        return value
    }

    public var refusal: EstimationRefusal? {
        guard case let .refused(value) = self else { return nil }
        return value
    }

    /// The estimate whether or not it was published. Use this only to explain a
    /// refusal, never to act on one.
    public var underlying: EffectiveVoteEstimate {
        switch self {
        case let .estimated(value): return value
        case let .refused(value): return value.withheld
        }
    }

    /// Effective votes, and only when the policy allowed them to be quoted.
    public var publishedEffectiveVotes: Double? { estimate?.effectiveVotes }

    public var summary: String {
        switch self {
        case let .estimated(value): return value.summary
        case let .refused(value): return value.summary
        }
    }
}
