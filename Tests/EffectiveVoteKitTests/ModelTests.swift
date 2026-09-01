import Foundation
import Testing
@testable import EffectiveVoteKit

@Suite("JudgeIdentity and JudgePair")
struct IdentityTests {
    @Test("identity carries its raw value and orders lexically")
    func identity() {
        let judge: JudgeIdentity = "beta-1"
        #expect(judge.rawValue == "beta-1")
        #expect(judge.description == "beta-1")
        #expect(JudgeIdentity("alpha") < judge)
        #expect(!(judge < JudgeIdentity("alpha")))
    }

    @Test("a pair normalises its order whichever way it is built")
    func pairOrdering() {
        let forward = JudgePair("alpha", "beta")
        let backward = JudgePair("beta", "alpha")
        #expect(forward == backward)
        #expect(forward.first == "alpha")
        #expect(forward.second == "beta")
        #expect(forward.description == "alpha x beta")
        #expect(!forward.isSelfPair)
        #expect(JudgePair("alpha", "alpha").isSelfPair)
    }

    @Test("pairs sort by first name then second")
    func pairComparison() {
        #expect(JudgePair("a", "b") < JudgePair("a", "c"))
        #expect(JudgePair("a", "z") < JudgePair("b", "c"))
        #expect(!(JudgePair("b", "c") < JudgePair("a", "z")))
        #expect(!(JudgePair("a", "c") < JudgePair("a", "b")))
    }
}

@Suite("Verdict")
struct VerdictTests {
    @Test("only affirm and deny are cast")
    func casting() {
        #expect(Verdict.affirm.isCast)
        #expect(Verdict.deny.isCast)
        #expect(!Verdict.abstain.isCast)
    }

    @Test("abstain has no indicator, and each case has its own symbol")
    func indicators() {
        #expect(Verdict.affirm.indicator == true)
        #expect(Verdict.deny.indicator == false)
        #expect(Verdict.abstain.indicator == nil)
        #expect(Verdict.affirm.symbol == "+")
        #expect(Verdict.deny.symbol == "-")
        #expect(Verdict.abstain.symbol == ".")
        #expect(Verdict.allCases.count == 3)
    }
}

@Suite("PanelObservation")
struct ObservationTests {
    private func observation(
        _ verdicts: [JudgeIdentity: Verdict],
        truth: Verdict? = .affirm
    ) -> PanelObservation {
        PanelObservation(id: "i", verdicts: verdicts, truth: truth)
    }

    @Test("counts split affirm, deny and abstain, and only cast votes make a margin")
    func counting() {
        let item = observation(["a": .affirm, "b": .affirm, "c": .deny, "d": .abstain])
        #expect(item.affirmCount == 2)
        #expect(item.denyCount == 1)
        #expect(item.abstainCount == 1)
        #expect(item.castCount == 3)
        #expect(item.margin == 1)
        #expect(item.isPivotal)
        #expect(item.judges == ["a", "b", "c", "d"])
    }

    @Test("majority is nil on a tie and on an all-abstain item")
    func majority() {
        #expect(observation(["a": .affirm, "b": .deny]).majority == nil)
        #expect(observation(["a": .affirm, "b": .affirm]).majority == .affirm)
        #expect(observation(["a": .deny, "b": .deny]).majority == .deny)
        #expect(observation(["a": .abstain]).majority == nil)
        #expect(observation(["a": .abstain]).margin == 0)
        #expect(!observation(["a": .affirm, "b": .deny]).isPivotal)
    }

    @Test("majority correctness needs a usable label and a majority")
    func correctness() {
        #expect(observation(["a": .affirm, "b": .affirm], truth: .affirm).majorityIsCorrect == true)
        #expect(observation(["a": .deny, "b": .deny], truth: .affirm).majorityIsCorrect == false)
        #expect(observation(["a": .affirm, "b": .affirm], truth: nil).majorityIsCorrect == nil)
        #expect(observation(["a": .affirm, "b": .affirm], truth: .abstain).majorityIsCorrect == nil)
        #expect(observation(["a": .affirm, "b": .deny], truth: .affirm).majorityIsCorrect == nil)
    }

    @Test("error indicator refuses on a missing judge, an abstention or a missing label")
    func errorIndicator() {
        let item = observation(["a": .affirm, "b": .deny, "c": .abstain], truth: .affirm)
        #expect(item.errorIndicator(for: "a") == false)
        #expect(item.errorIndicator(for: "b") == true)
        #expect(item.errorIndicator(for: "c") == nil)
        #expect(item.errorIndicator(for: "missing") == nil)
        #expect(observation(["a": .affirm], truth: nil).errorIndicator(for: "a") == nil)
        #expect(observation(["a": .affirm], truth: .abstain).errorIndicator(for: "a") == nil)
    }

    @Test("affirm indicator and verdict lookup")
    func affirmIndicator() {
        let item = observation(["a": .affirm, "b": .deny, "c": .abstain])
        #expect(item.affirmIndicator(for: "a") == true)
        #expect(item.affirmIndicator(for: "b") == false)
        #expect(item.affirmIndicator(for: "c") == nil)
        #expect(item.affirmIndicator(for: "missing") == nil)
        #expect(item.verdict(of: "a") == .affirm)
        #expect(item.verdict(of: "missing") == nil)
    }

    @Test("the printed line is sorted and shows every symbol")
    func line() {
        let item = observation(["b": .deny, "a": .affirm, "c": .abstain])
        #expect(item.line == "i: a+ b- c.")
    }
}

@Suite("MarginStratum and CorrelationBasis")
struct StratumAndBasisTests {
    @Test("each stratum admits the decisions it names")
    func membership() {
        let pivotal = PanelObservation(id: "p", verdicts: ["a": .affirm, "b": .deny, "c": .affirm])
        let settled = PanelObservation(id: "s", verdicts: ["a": .affirm, "b": .affirm, "c": .affirm])
        #expect(MarginStratum.all.contains(pivotal))
        #expect(MarginStratum.all.contains(settled))
        #expect(MarginStratum.pivotal.contains(pivotal))
        #expect(!MarginStratum.pivotal.contains(settled))
        #expect(!MarginStratum.settled.contains(pivotal))
        #expect(MarginStratum.settled.contains(settled))
    }

    @Test("every stratum and basis describes itself")
    func summaries() {
        for stratum in MarginStratum.allCases {
            #expect(!stratum.summary.isEmpty)
        }
        for basis in CorrelationBasis.allCases {
            #expect(!basis.summary.isEmpty)
        }
        #expect(MarginStratum.allCases.count == 3)
    }

    @Test("only the error basis needs labels, and each reads its own indicator")
    func basisIndicators() {
        let item = PanelObservation(id: "i", verdicts: ["a": .deny], truth: .affirm)
        #expect(!CorrelationBasis.verdictAgreement.requiresLabels)
        #expect(CorrelationBasis.errorAgreement.requiresLabels)
        #expect(CorrelationBasis.verdictAgreement.indicator(for: "a", in: item) == false)
        #expect(CorrelationBasis.errorAgreement.indicator(for: "a", in: item) == true)
    }
}
