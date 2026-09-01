import Foundation
import Testing
@testable import EffectiveVoteKit

@Suite("PanelLedger")
struct LedgerTests {
    private func item(_ id: String) -> PanelObservation {
        PanelObservation(id: id, verdicts: ["a": .affirm, "b": .deny, "c": .affirm], truth: .affirm)
    }

    @Test("an empty ledger starts with nothing")
    func empty() async {
        let ledger = PanelLedger()
        #expect(await ledger.count == 0)
        #expect(await ledger.history.isEmpty)
        #expect(await ledger.duplicatesRejected == 0)
    }

    @Test("the initialiser applies the same duplicate rule as record")
    func initialiserDeduplicates() async {
        let ledger = PanelLedger([item("1"), item("2"), item("1")])
        #expect(await ledger.count == 2)
        #expect(await ledger.duplicatesRejected == 1)
    }

    @Test("a repeated identifier is rejected rather than counted twice")
    func rejectsDuplicates() async {
        let ledger = PanelLedger()
        #expect(await ledger.record(item("1")))
        #expect(await ledger.record(item("1")) == false)
        #expect(await ledger.count == 1)
        #expect(await ledger.duplicatesRejected == 1)
    }

    @Test("a batch reports how many were new")
    func batch() async {
        let ledger = PanelLedger([item("1")])
        let accepted = await ledger.record(contentsOf: [item("1"), item("2"), item("3"), item("2")])
        #expect(accepted == 2)
        #expect(await ledger.count == 3)
        #expect(await ledger.duplicatesRejected == 2)
        #expect(await ledger.history.judges == ["a", "b", "c"])
    }

    @Test("the ledger audits what it holds")
    func audits() async {
        let ledger = PanelLedger(Fixture.paired(count: 90).observations)
        let estimator = EffectiveVoteEstimator(
            policy: IntervalWidthPolicy(minimumObservations: 10, maximumIntervalWidth: 99)
        )
        let audit = await ledger.audit(using: estimator)
        #expect(audit.totalObservations == 90)
        #expect(audit.overall.estimate != nil)
    }

    @Test("concurrent recording keeps one consistent sequence")
    func concurrent() async {
        let ledger = PanelLedger()
        await withTaskGroup(of: Void.self) { group in
            for index in 0..<50 {
                group.addTask { await ledger.record(self.item("i\(index)")) }
            }
        }
        #expect(await ledger.count == 50)
        #expect(await ledger.duplicatesRejected == 0)
    }
}
