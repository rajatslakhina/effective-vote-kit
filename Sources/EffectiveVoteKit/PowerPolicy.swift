import Foundation

/// Whether an estimate rests on enough evidence to be published.
public enum PowerVerdict: Sendable, Hashable {
    case sufficient
    case insufficient(RefusalGround)
}

/// Why an estimate was withheld. Each case carries the numbers that produced it,
/// so a refusal can be read without re-deriving anything.
public enum RefusalGround: Sendable, Hashable {
    /// Fewer items in the stratum than the policy's floor.
    case tooFewObservations(observed: Int, required: Int)
    /// Fewer than two judges, so there is no pair to correlate.
    case noPairToMeasure(judges: Int)
    /// Every pair was degenerate or empty.
    case noPairMeasurable(pairs: Int)
    /// The pairs could be scored but not bounded.
    case noIntervalAvailable(narrowestSample: Int, required: Int)
    /// The interval was produced and is too wide to act on.
    case intervalTooWide(width: Double, limit: Double)

    public var detail: String {
        switch self {
        case let .tooFewObservations(observed, required):
            return "\(observed) items in this stratum, policy requires \(required)"
        case let .noPairToMeasure(judges):
            return "\(judges) judge(s): a panel of fewer than two has no dependence to measure"
        case let .noPairMeasurable(pairs):
            return "all \(pairs) pair(s) were degenerate or empty, so no coefficient exists to average"
        case let .noIntervalAvailable(narrowest, required):
            return "thinnest pair has \(narrowest) items; the Fisher transform needs \(required)"
        case let .intervalTooWide(width, limit):
            return String(format: "interval spans %.2f effective votes, limit is %.2f", width, limit)
        }
    }
}

/// Decides whether a computed estimate has earned the right to be quoted.
public protocol PowerPolicy: Sendable {
    var name: String { get }
    /// A sentence saying where this policy's numbers came from, so a threshold
    /// is never anonymous in a report.
    var rationale: String { get }
    func evaluate(_ estimate: EffectiveVoteEstimate) -> PowerVerdict
}

/// The default policy: enough items, at least one measurable pair, an interval
/// that exists, and an interval narrow enough to distinguish the panel from a
/// materially different one.
public struct IntervalWidthPolicy: PowerPolicy {
    public let name = "interval-width"
    public let minimumObservations: Int
    /// Maximum acceptable span of the effective-vote interval.
    public let maximumIntervalWidth: Double
    public let rationale: String

    public init(
        minimumObservations: Int = 30,
        maximumIntervalWidth: Double = 2.0,
        rationale: String = "30 items is the smallest sample at which the Fisher interval on a "
            + "moderate correlation stops spanning most of the range; a 2.00-vote span is the "
            + "width at which 'nine judges' and 'seven judges' stop being distinguishable claims."
    ) {
        self.minimumObservations = minimumObservations
        self.maximumIntervalWidth = maximumIntervalWidth
        self.rationale = rationale
    }

    public func evaluate(_ estimate: EffectiveVoteEstimate) -> PowerVerdict {
        guard estimate.nominalJudges >= 2 else {
            return .insufficient(.noPairToMeasure(judges: estimate.nominalJudges))
        }
        guard estimate.observationCount >= minimumObservations else {
            return .insufficient(
                .tooFewObservations(observed: estimate.observationCount, required: minimumObservations)
            )
        }
        // A non-nil narrowest sample and a non-nil mean are the same condition:
        // both hold exactly when at least one pair produced a coefficient.
        guard let narrowest = estimate.narrowestSample else {
            return .insufficient(.noPairMeasurable(pairs: estimate.associations.count))
        }
        guard let width = estimate.intervalWidth else {
            return .insufficient(
                .noIntervalAvailable(narrowestSample: narrowest, required: FisherInterval.minimumSample)
            )
        }
        guard width <= maximumIntervalWidth else {
            return .insufficient(.intervalTooWide(width: width, limit: maximumIntervalWidth))
        }
        return .sufficient
    }
}
