import Foundation
import Testing
@testable import EffectiveVoteKit

@Suite("MeasuredDependence")
struct MeasuredDependenceTests {
    @Test("only measured pairs become portable edges")
    func exporting() {
        let estimate = Build.estimate(judges: 3, associations: [
            Build.association("a", coefficient: 0.4, interval: 0.3...0.5),
            Build.association("b", coefficient: nil)
        ])
        let edges = estimate.measuredDependencies()
        #expect(edges.count == 1)
        #expect(edges[0].strength == 0.4)
        #expect(edges[0].sampleSize == 100)
        #expect(edges[0].basis == .errorAgreement)
        #expect(edges[0].stratum == .all)
        #expect(edges[0].summary.contains("0.4000"))
        #expect(edges[0].summary.contains("all items"))
    }
}

@Suite("DependenceDiscrepancy")
struct DiscrepancyTests {
    private func measured(_ strength: Double, interval: ClosedRange<Double>?) -> MeasuredDependence {
        MeasuredDependence(
            pair: JudgePair("a", "b"),
            strength: strength,
            sampleSize: 100,
            interval: interval,
            basis: .errorAgreement,
            stratum: .all
        )
    }

    @Test("excess is measurement minus declaration, in that order")
    func excess() {
        let item = DependenceDiscrepancy(
            pair: JudgePair("a", "b"),
            declared: 0.2,
            measured: measured(0.5, interval: 0.4...0.6)
        )
        #expect(abs(item.excess - 0.3) < 1e-12)
    }

    @Test("a declaration inside the interval is consistent, outside it is not")
    func consistency() {
        let inside = DependenceDiscrepancy(
            pair: JudgePair("a", "b"), declared: 0.5, measured: measured(0.5, interval: 0.4...0.6)
        )
        let outside = DependenceDiscrepancy(
            pair: JudgePair("a", "b"), declared: 0.0, measured: measured(0.5, interval: 0.4...0.6)
        )
        #expect(inside.declarationIsConsistent == true)
        #expect(outside.declarationIsConsistent == false)
        #expect(inside.summary.contains("consistent with the interval"))
        #expect(outside.summary.contains("outside the interval"))
    }

    @Test("no interval means the declaration was untested, not contradicted")
    func untested() {
        let item = DependenceDiscrepancy(
            pair: JudgePair("a", "b"), declared: 0.0, measured: measured(0.5, interval: nil)
        )
        #expect(item.declarationIsConsistent == nil)
        #expect(item.summary.contains("untested"))
    }

    @Test("pairs nobody declared are skipped rather than scored as independent")
    func undeclaredPairsAreSkipped() {
        let estimate = Build.estimate(judges: 3, associations: [
            Build.association("a", coefficient: 0.4, interval: 0.3...0.5),
            Build.association("b", coefficient: 0.7, interval: 0.6...0.8)
        ])
        let declared = [JudgePair(JudgeIdentity("a"), "z"): 0.1]
        let found = estimate.discrepancies(against: declared)
        #expect(found.count == 1)
        #expect(found[0].pair == JudgePair(JudgeIdentity("a"), "z"))
        #expect(abs(found[0].excess - 0.3) < 1e-12)
        #expect(estimate.discrepancies(against: [:]).isEmpty)
    }
}
