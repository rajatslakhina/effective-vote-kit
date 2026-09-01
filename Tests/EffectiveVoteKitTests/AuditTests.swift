import Foundation
import Testing
@testable import EffectiveVoteKit

@Suite("PanelAudit")
struct AuditTests {
    private func outcome(votes rho: Double, observations: Int = 800, judges: Int = 9) -> EstimationOutcome {
        .estimated(
            Build.estimate(judges: judges, observations: observations, associations: [
                Build.association("a", coefficient: rho, interval: (rho - 0.05)...(rho + 0.05))
            ])
        )
    }

    private var refusal: EstimationOutcome {
        .refused(
            EstimationRefusal(
                ground: .tooFewObservations(observed: 12, required: 30),
                policyName: "interval-width",
                policyRationale: "because",
                withheld: Build.estimate(judges: 9, observations: 12, associations: [])
            )
        )
    }

    private func audit(overall: EstimationOutcome, pivotal: EstimationOutcome, total: Int = 800) -> PanelAudit {
        PanelAudit(
            basis: .errorAgreement,
            scorerName: "phi",
            policyName: "interval-width",
            overall: overall,
            pivotal: pivotal,
            totalObservations: total,
            labelledObservations: total
        )
    }

    @Test("a more correlated pivotal subset survives selection and is a finding")
    func finding() throws {
        let result = audit(
            overall: outcome(votes: 0.2),
            pivotal: outcome(votes: 0.6, observations: 76)
        )
        #expect(try #require(result.pivotalPenalty) > 0)
        #expect(result.comparison.isFinding)
        #expect(result.isWorseWhereItMatters)
        #expect(result.lines.contains { $0.contains("FEWER") })
    }

    @Test("a less correlated pivotal subset is the null direction, not good news")
    func nullDirection() throws {
        let result = audit(
            overall: outcome(votes: 0.6),
            pivotal: outcome(votes: 0.2, observations: 76)
        )
        #expect(try #require(result.pivotalPenalty) < 0)
        #expect(!result.comparison.isFinding)
        #expect(!result.isWorseWhereItMatters)
        #expect(result.comparison.summary.contains("null result"))
    }

    @Test("a refusal on either side leaves nothing to subtract, and names which side")
    func notComputable() {
        let pivotalRefused = audit(overall: outcome(votes: 0.2), pivotal: refusal)
        #expect(pivotalRefused.pivotalPenalty == nil)
        #expect(pivotalRefused.comparison.summary.contains("pivotal estimate was refused"))
        #expect(!pivotalRefused.isWorseWhereItMatters)

        let overallRefused = audit(overall: refusal, pivotal: outcome(votes: 0.2))
        #expect(overallRefused.comparison.summary.contains("overall estimate was refused"))
        #expect(overallRefused.lines.contains { $0.contains("not computable") })
    }

    @Test("pivotal share is zero on an empty history rather than a division")
    func share() {
        let empty = audit(overall: refusal, pivotal: refusal, total: 0)
        #expect(empty.pivotalShare == 0)
        let populated = audit(
            overall: outcome(votes: 0.2),
            pivotal: outcome(votes: 0.2, observations: 80),
            total: 800
        )
        #expect(abs(populated.pivotalShare - 0.1) < 1e-12)
    }

    @Test("the printed lines carry the basis, the counts and both outcomes")
    func lines() {
        let result = audit(overall: outcome(votes: 0.2), pivotal: outcome(votes: 0.2, observations: 76))
        #expect(result.lines.count == 5)
        #expect(result.lines[0].contains("errorAgreement"))
        #expect(result.lines[1].contains("800 items"))
        #expect(result.lines[2].hasPrefix("overall"))
        #expect(result.lines[3].hasPrefix("pivotal"))
    }
}

@Suite("EffectiveVoteEstimator")
struct EstimatorTests {
    @Test("a pair planted as identical measures as identical")
    func recoversPlantedStructure() throws {
        let history = Fixture.paired(count: 90)
        let estimator = EffectiveVoteEstimator(basis: .errorAgreement)
        let shared = estimator.associate(JudgePair("a", "b"), in: history)
        let mixed = estimator.associate(JudgePair("a", "c"), in: history)
        #expect(try #require(shared.coefficient) == 1)
        #expect(try #require(mixed.coefficient) < 0.5)
        #expect(shared.scorerName == "phi")
        #expect(shared.basis == .errorAgreement)
    }

    @Test("judges come from the whole history, not from the slice being measured")
    func nominalCountIsNotSliceLocal() {
        let history = Fixture.paired(count: 90)
        let estimator = EffectiveVoteEstimator()
        let overall = estimator.estimate(history, stratum: .all)
        let pivotal = estimator.estimate(history, stratum: .pivotal)
        #expect(overall.nominalJudges == 3)
        #expect(pivotal.nominalJudges == 3)
        #expect(pivotal.observationCount < overall.observationCount)
        #expect(pivotal.stratum == .pivotal)
    }

    @Test("the estimator publishes or refuses according to the policy it was given")
    func outcomeFollowsPolicy() {
        let history = Fixture.paired(count: 90)
        let strict = EffectiveVoteEstimator(policy: IntervalWidthPolicy(minimumObservations: 500))
        #expect(strict.outcome(history, stratum: .all).refusal != nil)
        let relaxed = EffectiveVoteEstimator(
            policy: IntervalWidthPolicy(minimumObservations: 10, maximumIntervalWidth: 99)
        )
        #expect(relaxed.outcome(history, stratum: .all).estimate != nil)
    }

    @Test("an audit measures both strata and reports the history it saw")
    func audit() {
        let history = Fixture.paired(count: 90)
        let estimator = EffectiveVoteEstimator(
            scorer: CohensKappaScorer(),
            basis: .verdictAgreement,
            policy: IntervalWidthPolicy(minimumObservations: 10, maximumIntervalWidth: 99)
        )
        let result = estimator.audit(history)
        #expect(result.totalObservations == 90)
        #expect(result.labelledObservations == 90)
        #expect(result.scorerName == "kappa")
        #expect(result.basis == .verdictAgreement)
        #expect(result.overall.underlying.observationCount == 90)
    }
}
