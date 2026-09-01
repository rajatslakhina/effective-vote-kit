import EffectiveVoteKit
import Foundation

/// A fixed-seed generator, so the demo prints the same bytes on every machine.
/// Nothing here is cryptographic and it is not trying to be.
struct Rng {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> Double {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Double(state >> 11) / Double(UInt64(1) << 53)
    }

    mutating func chance(_ probability: Double) -> Bool { next() < probability }
}

/// Nine judges in three families. Members of a family share a failure mode, and
/// every family shares the item's difficulty, which is the structure the whole
/// package is built to recover.
enum Panel {
    static let families: [(name: String, members: [JudgeIdentity])] = [
        ("alpha", ["alpha-1", "alpha-2", "alpha-3"]),
        ("beta", ["beta-1", "beta-2", "beta-3"]),
        ("gamma", ["gamma-1", "gamma-2", "gamma-3"])
    ]

    static var judges: [JudgeIdentity] { families.flatMap(\.members) }

    static func family(of judge: JudgeIdentity) -> String {
        families.first { $0.members.contains(judge) }?.name ?? "unknown"
    }

    /// Two judges are planted as dependent exactly when they share a family.
    static func sharesFamily(_ pair: JudgePair) -> Bool {
        family(of: pair.first) == family(of: pair.second)
    }
}

enum Fixtures {
    /// Probability a family slips together on a hard item.
    static let familySlipWhenHard = 0.55
    /// Probability a family slips together on an easy item.
    static let familySlipWhenEasy = 0.08
    /// Probability a member errs given its family slipped.
    static let memberErrGivenSlip = 0.85
    /// Probability a member errs on its own on a hard item.
    static let memberErrHard = 0.18
    /// Probability a member errs on its own on an easy item.
    static let memberErrEasy = 0.03
    static let hardShare = 0.25
    static let abstainRate = 0.02

    static func history(items: Int, seed: UInt64 = 20_260_901) -> ObservationHistory {
        var rng = Rng(seed: seed)
        var observations: [PanelObservation] = []
        for index in 0..<items {
            let truth: Verdict = rng.chance(0.5) ? .affirm : .deny
            let isHard = rng.chance(hardShare)
            var verdicts: [JudgeIdentity: Verdict] = [:]
            for family in Panel.families {
                let slipped = rng.chance(isHard ? familySlipWhenHard : familySlipWhenEasy)
                for member in family.members {
                    if rng.chance(abstainRate) {
                        verdicts[member] = .abstain
                        continue
                    }
                    let ownRate = isHard ? memberErrHard : memberErrEasy
                    let errs = slipped ? rng.chance(memberErrGivenSlip) : rng.chance(ownRate)
                    verdicts[member] = errs ? opposite(truth) : truth
                }
            }
            observations.append(
                PanelObservation(id: String(format: "item-%03d", index), verdicts: verdicts, truth: truth)
            )
        }
        return ObservationHistory(observations)
    }

    /// A history with one judge that affirms unconditionally. Not broken input:
    /// it is the commonest real shape of a judge with no variance.
    static func withConstantJudge(_ history: ObservationHistory) -> ObservationHistory {
        adding("always-yes", to: history) { _ in .affirm }
    }

    /// A history with one judge that is never wrong. Also not broken input: it is
    /// what a held-out reference annotator looks like when it is put on the panel.
    static func withInfallibleJudge(_ history: ObservationHistory) -> ObservationHistory {
        adding("never-wrong", to: history) { $0.truth ?? .affirm }
    }

    static func adding(
        _ name: JudgeIdentity,
        to history: ObservationHistory,
        verdict: (PanelObservation) -> Verdict
    ) -> ObservationHistory {
        ObservationHistory(
            history.observations.map { observation in
                var verdicts = observation.verdicts
                verdicts[name] = verdict(observation)
                return PanelObservation(id: observation.id, verdicts: verdicts, truth: observation.truth)
            }
        )
    }

    /// What an architecture review would have written down: same family means
    /// entangled, different families mean independent.
    static func declaredStrengths() -> [JudgePair: Double] {
        var declared: [JudgePair: Double] = [:]
        let names = Panel.judges
        for (index, one) in names.enumerated() {
            for other in names[(index + 1)...] {
                let pair = JudgePair(one, other)
                declared[pair] = Panel.sharesFamily(pair) ? 0.60 : 0.00
            }
        }
        return declared
    }

    static func opposite(_ verdict: Verdict) -> Verdict {
        verdict == .affirm ? .deny : .affirm
    }
}
