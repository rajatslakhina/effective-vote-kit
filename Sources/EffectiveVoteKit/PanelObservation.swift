import Foundation

/// One item put to a panel, with whatever each judge said about it.
///
/// `truth` is optional on purpose. A history with no labels can still be
/// measured — judges that agree with each other agree whether or not anyone
/// knows who was right — but it measures a *different quantity*, and
/// `CorrelationBasis` is where that difference is made explicit.
public struct PanelObservation: Sendable, Hashable, Identifiable {
    public let id: String
    public let verdicts: [JudgeIdentity: Verdict]
    /// The correct answer, when it is known. `abstain` is not a valid truth and
    /// is treated as no label at all by `errorIndicator(for:)`.
    public let truth: Verdict?

    public init(id: String, verdicts: [JudgeIdentity: Verdict], truth: Verdict? = nil) {
        self.id = id
        self.verdicts = verdicts
        self.truth = truth
    }

    public var judges: [JudgeIdentity] { verdicts.keys.sorted() }

    public var affirmCount: Int { verdicts.values.filter { $0 == .affirm }.count }

    public var denyCount: Int { verdicts.values.filter { $0 == .deny }.count }

    public var abstainCount: Int { verdicts.values.filter { $0 == .abstain }.count }

    /// Votes that actually counted. Abstentions are excluded.
    public var castCount: Int { affirmCount + denyCount }

    /// How far from a tie the panel landed. A margin of 0 is a deadlock and a
    /// margin of 1 is the only state in which one judge changing its mind would
    /// change the answer.
    public var margin: Int { abs(affirmCount - denyCount) }

    /// The side that won, or `nil` for a tie or an all-abstain item.
    public var majority: Verdict? {
        if affirmCount > denyCount { return .affirm }
        if denyCount > affirmCount { return .deny }
        return nil
    }

    /// Whether a single substituted vote could have flipped the outcome.
    ///
    /// This is the population the whole package exists to separate out. An
    /// aggregate dependence number averaged over every item includes decisions
    /// that no amount of extra information could have changed.
    public var isPivotal: Bool { margin == 1 }

    /// Whether the panel's majority matched the label, or `nil` when there is no
    /// label or no majority.
    public var majorityIsCorrect: Bool? {
        guard let truth, truth.isCast, let majority else { return nil }
        return majority == truth
    }

    public func verdict(of judge: JudgeIdentity) -> Verdict? { verdicts[judge] }

    /// `true` when this judge got the item wrong. `nil` when it abstained, was
    /// not asked, or the item carries no usable label.
    public func errorIndicator(for judge: JudgeIdentity) -> Bool? {
        guard let truth, truth.isCast else { return nil }
        guard let cast = verdicts[judge], cast.isCast else { return nil }
        return cast != truth
    }

    /// `true` when this judge said yes. `nil` when it abstained or was not asked.
    public func affirmIndicator(for judge: JudgeIdentity) -> Bool? {
        verdicts[judge]?.indicator
    }

    public var line: String {
        let cells = verdicts.sorted { $0.key < $1.key }.map { "\($0.key)\($0.value.symbol)" }
        return "\(id): \(cells.joined(separator: " "))"
    }
}
