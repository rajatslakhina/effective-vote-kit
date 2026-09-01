import Foundation

/// What the pairwise coefficient is measured *between*.
///
/// The distinction is the reason this package does not report a single number.
/// Two judges that both say yes to easy items look correlated on
/// `verdictAgreement` even if they never make the same mistake; what shrinks a
/// panel's information is `errorAgreement`, and that one cannot be computed
/// without labels. Asking for it on an unlabelled history is not approximated
/// or silently downgraded — it refuses.
public enum CorrelationBasis: String, Sendable, Hashable, Codable, CaseIterable {
    /// Correlation between "judge said affirm" indicators. Always computable.
    case verdictAgreement
    /// Correlation between "judge got it wrong" indicators. Needs a label on the
    /// observation, and is the quantity that governs effective panel size.
    case errorAgreement

    public var requiresLabels: Bool { self == .errorAgreement }

    /// Extracts this basis's indicator for one judge on one item, or `nil` when
    /// the item cannot speak to it.
    public func indicator(
        for judge: JudgeIdentity,
        in observation: PanelObservation
    ) -> Bool? {
        switch self {
        case .verdictAgreement: return observation.affirmIndicator(for: judge)
        case .errorAgreement: return observation.errorIndicator(for: judge)
        }
    }

    public var summary: String {
        switch self {
        case .verdictAgreement: return "agreement between votes"
        case .errorAgreement: return "agreement between mistakes"
        }
    }
}
