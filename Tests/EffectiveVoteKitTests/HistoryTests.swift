import Foundation
import Testing
@testable import EffectiveVoteKit

enum Fixture {
    /// Builds a history in which `a` and `b` agree on every error and `c` is
    /// independent of both, so the expected structure is known in advance.
    static func paired(count: Int) -> ObservationHistory {
        ObservationHistory((0..<count).map { index in
            let truth: Verdict = index.isMultiple(of: 2) ? .affirm : .deny
            let shared: Verdict = index % 3 == 0 ? flip(truth) : truth
            let solo: Verdict = index % 5 == 0 ? flip(truth) : truth
            return PanelObservation(
                id: "i\(index)",
                verdicts: ["a": shared, "b": shared, "c": solo],
                truth: truth
            )
        })
    }

    static func flip(_ verdict: Verdict) -> Verdict {
        verdict == .affirm ? .deny : .affirm
    }
}

@Suite("ContingencyTable")
struct ContingencyTableTests {
    @Test("counting walks all four cells")
    func counting() {
        let table = ContingencyTable(pairs: [
            (true, true), (true, true),
            (true, false),
            (false, true), (false, true), (false, true),
            (false, false)
        ])
        #expect(table.bothTrue == 2)
        #expect(table.leftOnly == 1)
        #expect(table.rightOnly == 3)
        #expect(table.bothFalse == 1)
        #expect(table.total == 7)
        #expect(table.leftTrueCount == 3)
        #expect(table.rightTrueCount == 5)
        #expect(table.description == "[tt 2 tf 1 ft 3 ff 1]")
    }

    @Test("a constant indicator on either side is degenerate")
    func degeneracy() {
        #expect(ContingencyTable(bothTrue: 0, leftOnly: 0, rightOnly: 2, bothFalse: 2).hasDegenerateMargin)
        #expect(ContingencyTable(bothTrue: 2, leftOnly: 2, rightOnly: 0, bothFalse: 0).hasDegenerateMargin)
        #expect(ContingencyTable(bothTrue: 0, leftOnly: 2, rightOnly: 0, bothFalse: 2).hasDegenerateMargin)
        #expect(ContingencyTable(bothTrue: 2, leftOnly: 0, rightOnly: 2, bothFalse: 0).hasDegenerateMargin)
        #expect(!ContingencyTable(bothTrue: 1, leftOnly: 1, rightOnly: 1, bothFalse: 1).hasDegenerateMargin)
    }

    @Test("an empty table reports zero agreement rather than dividing by nothing")
    func empty() {
        let table = ContingencyTable(pairs: [])
        #expect(table.total == 0)
        #expect(table.observedAgreement == 0)
        #expect(table.chanceAgreement == 0)
    }

    @Test("observed and chance agreement on a balanced table")
    func agreement() {
        let table = ContingencyTable(bothTrue: 3, leftOnly: 1, rightOnly: 1, bothFalse: 3)
        #expect(abs(table.observedAgreement - 0.75) < 1e-12)
        #expect(abs(table.chanceAgreement - 0.5) < 1e-12)
    }
}

@Suite("ObservationHistory")
struct HistoryTests {
    @Test("an empty history has nothing to offer")
    func empty() {
        let history = ObservationHistory()
        #expect(history.isEmpty)
        #expect(history.count == 0)
        #expect(history.judges.isEmpty)
        #expect(history.pairs.isEmpty)
        #expect(history.labelledCount == 0)
        #expect(history.pivotalCount == 0)
    }

    @Test("judges and pairs are collected across the whole history and sorted")
    func roster() {
        let history = ObservationHistory([
            PanelObservation(id: "1", verdicts: ["b": .affirm, "a": .deny]),
            PanelObservation(id: "2", verdicts: ["c": .affirm, "a": .affirm])
        ])
        #expect(history.judges == ["a", "b", "c"])
        #expect(history.pairs == [JudgePair("a", "b"), JudgePair("a", "c"), JudgePair("b", "c")])
    }

    @Test("labelled and pivotal counts only include what qualifies")
    func counts() {
        let history = ObservationHistory([
            PanelObservation(id: "1", verdicts: ["a": .affirm, "b": .deny, "c": .affirm], truth: .affirm),
            PanelObservation(id: "2", verdicts: ["a": .affirm, "b": .affirm, "c": .affirm], truth: nil),
            PanelObservation(id: "3", verdicts: ["a": .affirm, "b": .affirm, "c": .affirm], truth: .abstain)
        ])
        #expect(history.labelledCount == 1)
        #expect(history.pivotalCount == 1)
        #expect(history.filtered(to: .pivotal).count == 1)
        #expect(history.filtered(to: .settled).count == 2)
        #expect(history.filtered(to: .all).count == 3)
        #expect(history.appending(PanelObservation(id: "4", verdicts: [:])).count == 4)
    }

    @Test("alignment drops items where either judge said nothing usable")
    func alignment() {
        let history = ObservationHistory([
            PanelObservation(id: "1", verdicts: ["a": .affirm, "b": .affirm], truth: .affirm),
            PanelObservation(id: "2", verdicts: ["a": .abstain, "b": .affirm], truth: .affirm),
            PanelObservation(id: "3", verdicts: ["a": .affirm], truth: .affirm),
            PanelObservation(id: "4", verdicts: ["a": .deny, "b": .affirm], truth: nil)
        ])
        let pair = JudgePair("a", "b")
        #expect(history.alignedIndicators(for: pair, basis: .verdictAgreement).count == 2)
        #expect(history.alignedIndicators(for: pair, basis: .errorAgreement).count == 1)
        #expect(history.table(for: pair, basis: .errorAgreement).total == 1)
    }
}
