import Foundation

/// What, if anything, can be concluded from holding the pivotal estimate against
/// the overall one.
///
/// Selecting the one-vote-margin subset means conditioning on the sum of the
/// votes being nearly fixed, and the votes are the very things being correlated.
/// That is a collider: conditioning on it pushes the measured correlation
/// **down** whether or not any real dependence changed. So the comparison is
/// one-sided, and this type is the shape of that asymmetry.
public enum StratumComparison: Sendable, Hashable {
    /// One side was refused, so there is nothing to subtract.
    case notComputable(reason: String)
    /// The pivotal subset measured as *less* dependent. Selection alone produces
    /// this, so it is not evidence that the panel is healthier where decisions
    /// are close. It is the null result.
    case withinSelectionEffect(delta: Double)
    /// The pivotal subset measured as *more* dependent, against the direction
    /// selection pushes. A collider cannot manufacture this, so it survives as a
    /// finding: the panel is genuinely more entangled where one vote decides.
    case dependenceSurvivesSelection(delta: Double)

    /// Effective votes overall minus effective votes on the pivotal subset.
    public var delta: Double? {
        switch self {
        case .notComputable: return nil
        case let .withinSelectionEffect(value), let .dependenceSurvivesSelection(value): return value
        }
    }

    /// Whether this comparison is evidence of anything at all.
    public var isFinding: Bool {
        if case .dependenceSurvivesSelection = self { return true }
        return false
    }

    public var summary: String {
        switch self {
        case let .notComputable(reason):
            return "not computable: \(reason)"
        case let .withinSelectionEffect(delta):
            return String(
                format: "pivotal subset holds %.2f MORE effective votes - the direction margin "
                    + "selection pushes on its own, so this is the null result, not good news",
                -delta
            )
        case let .dependenceSurvivesSelection(delta):
            return String(
                format: "pivotal subset holds %.2f FEWER effective votes - selection cannot "
                    + "manufacture this direction, so the panel really is more entangled where one vote decides",
                delta
            )
        }
    }
}
