import Foundation
import Testing
@testable import EffectiveVoteKit

enum Build {
    static func association(
        _ name: String,
        coefficient: Double?,
        interval: ClosedRange<Double>? = nil,
        sample: Int = 100
    ) -> PairwiseAssociation {
        let half = sample / 4
        return PairwiseAssociation(
            pair: JudgePair(JudgeIdentity(name), "z"),
            basis: .errorAgreement,
            scorerName: "phi",
            table: ContingencyTable(bothTrue: half, leftOnly: half, rightOnly: half, bothFalse: sample - 3 * half),
            coefficient: coefficient,
            interval: interval
        )
    }

    static func estimate(
        judges: Int,
        observations: Int = 100,
        associations: [PairwiseAssociation],
        stratum: MarginStratum = .all
    ) -> EffectiveVoteEstimate {
        EffectiveVoteEstimate(
            stratum: stratum,
            basis: .errorAgreement,
            scorerName: "phi",
            nominalJudges: judges,
            observationCount: observations,
            associations: associations
        )
    }
}

@Suite("EffectiveVoteEstimate")
struct EstimateTests {
    @Test("the design effect matches the arithmetic it claims")
    func designEffect() {
        #expect(abs(EffectiveVoteEstimate.designEffect(judges: 9, rho: 0.5) - 1.8) < 1e-12)
        #expect(abs(EffectiveVoteEstimate.designEffect(judges: 9, rho: 0) - 9) < 1e-12)
        // A negative mean is floored, capping the result at the nominal count.
        #expect(abs(EffectiveVoteEstimate.designEffect(judges: 9, rho: -0.5) - 9) < 1e-12)
    }

    @Test("mean, narrowest sample and effective votes come off the measured pairs")
    func measured() throws {
        let estimate = Build.estimate(judges: 9, associations: [
            Build.association("a", coefficient: 0.4, interval: 0.3...0.5, sample: 100),
            Build.association("b", coefficient: 0.6, interval: 0.5...0.7, sample: 40)
        ])
        #expect(estimate.measuredAssociations.count == 2)
        #expect(estimate.unmeasurablePairs.isEmpty)
        #expect(abs(try #require(estimate.meanAssociation) - 0.5) < 1e-12)
        #expect(estimate.narrowestSample == 40)
        #expect(abs(try #require(estimate.effectiveVotes) - 1.8) < 1e-12)
        #expect(abs(try #require(estimate.lostVotes) - 7.2) < 1e-12)
        #expect(!estimate.isAntiCorrelated)
        #expect(estimate.summary.contains("2 effective votes") || estimate.summary.contains("1.80"))
    }

    @Test("bounds are averaged and the effective-vote interval runs the other way")
    func interval() throws {
        let estimate = Build.estimate(judges: 9, associations: [
            Build.association("a", coefficient: 0.4, interval: 0.2...0.6),
            Build.association("b", coefficient: 0.6, interval: 0.4...0.8)
        ])
        let interval = try #require(estimate.interval)
        // Mean bounds are 0.3 and 0.7; higher correlation gives fewer votes.
        #expect(abs(interval.lowerBound - EffectiveVoteEstimate.designEffect(judges: 9, rho: 0.7)) < 1e-12)
        #expect(abs(interval.upperBound - EffectiveVoteEstimate.designEffect(judges: 9, rho: 0.3)) < 1e-12)
        #expect(try #require(estimate.intervalWidth) > 0)
        #expect(estimate.summary.contains("["))
    }

    @Test("an anti-correlated panel is flagged and capped at nominal")
    func antiCorrelated() throws {
        let estimate = Build.estimate(judges: 4, associations: [
            Build.association("a", coefficient: -0.3, interval: (-0.5)...(-0.1))
        ])
        #expect(estimate.isAntiCorrelated)
        #expect(abs(try #require(estimate.effectiveVotes) - 4) < 1e-12)
    }

    @Test("no measurable pair means no mean, no votes and no interval")
    func nothingMeasured() {
        let estimate = Build.estimate(judges: 9, associations: [Build.association("a", coefficient: nil)])
        #expect(estimate.meanAssociation == nil)
        #expect(estimate.narrowestSample == nil)
        #expect(estimate.effectiveVotes == nil)
        #expect(estimate.lostVotes == nil)
        #expect(estimate.interval == nil)
        #expect(!estimate.isAntiCorrelated)
        #expect(estimate.summary.contains("no estimate"))
    }

    @Test("a panel of one has no pair to correlate")
    func singleJudge() {
        let estimate = Build.estimate(judges: 1, associations: [
            Build.association("a", coefficient: 0.4, interval: 0.3...0.5)
        ])
        #expect(estimate.effectiveVotes == nil)
        #expect(estimate.interval == nil)
    }

    @Test("a pair without an interval withholds the interval for the whole estimate")
    func partialIntervals() {
        let mixed = Build.estimate(judges: 9, associations: [
            Build.association("a", coefficient: 0.4, interval: 0.3...0.5),
            Build.association("b", coefficient: 0.6)
        ])
        #expect(mixed.interval == nil)
        #expect(mixed.intervalWidth == nil)
        #expect(mixed.effectiveVotes != nil)
        #expect(mixed.summary.contains("effective votes"))

        let none = Build.estimate(judges: 9, associations: [Build.association("a", coefficient: 0.4)])
        #expect(none.interval == nil)
    }
}

@Suite("StratumComparison")
struct ComparisonTests {
    @Test("only the direction selection cannot produce counts as a finding")
    func directions() {
        let survives = StratumComparison.dependenceSurvivesSelection(delta: 1.5)
        let within = StratumComparison.withinSelectionEffect(delta: -2.0)
        let none = StratumComparison.notComputable(reason: "refused")
        #expect(survives.isFinding)
        #expect(!within.isFinding)
        #expect(!none.isFinding)
        #expect(survives.delta == 1.5)
        #expect(within.delta == -2.0)
        #expect(none.delta == nil)
    }

    @Test("each case explains itself in the right direction")
    func summaries() {
        #expect(StratumComparison.dependenceSurvivesSelection(delta: 1.5).summary.contains("FEWER"))
        #expect(StratumComparison.withinSelectionEffect(delta: -2.0).summary.contains("MORE"))
        #expect(StratumComparison.withinSelectionEffect(delta: -2.0).summary.contains("null result"))
        #expect(StratumComparison.notComputable(reason: "refused").summary.contains("refused"))
    }
}
