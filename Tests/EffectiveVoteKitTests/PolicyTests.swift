import Foundation
import Testing
@testable import EffectiveVoteKit

@Suite("RefusalGround")
struct RefusalGroundTests {
    @Test("every ground carries the numbers that produced it")
    func details() {
        #expect(RefusalGround.tooFewObservations(observed: 12, required: 30).detail.contains("12 items"))
        #expect(RefusalGround.noPairToMeasure(judges: 1).detail.contains("1 judge"))
        #expect(RefusalGround.noPairMeasurable(pairs: 3).detail.contains("all 3 pair"))
        #expect(RefusalGround.noIntervalAvailable(narrowestSample: 2, required: 4).detail.contains("2 items"))
        #expect(RefusalGround.intervalTooWide(width: 3.98, limit: 2.0).detail.contains("3.98"))
    }
}

@Suite("IntervalWidthPolicy")
struct PolicyTests {
    private let policy = IntervalWidthPolicy()

    private func verdict(_ estimate: EffectiveVoteEstimate) -> PowerVerdict {
        policy.evaluate(estimate)
    }

    @Test("a well-evidenced estimate is allowed through")
    func sufficient() {
        let estimate = Build.estimate(judges: 9, observations: 800, associations: [
            Build.association("a", coefficient: 0.4, interval: 0.35...0.45)
        ])
        #expect(verdict(estimate) == .sufficient)
        #expect(policy.name == "interval-width")
        #expect(policy.rationale.contains("30 items"))
    }

    @Test("fewer than two judges leaves nothing to correlate")
    func noPair() {
        let estimate = Build.estimate(judges: 1, observations: 800, associations: [])
        #expect(verdict(estimate) == .insufficient(.noPairToMeasure(judges: 1)))
    }

    @Test("a thin stratum is refused before anything is computed")
    func tooFew() {
        let estimate = Build.estimate(judges: 9, observations: 12, associations: [
            Build.association("a", coefficient: 0.4, interval: 0.35...0.45)
        ])
        #expect(verdict(estimate) == .insufficient(.tooFewObservations(observed: 12, required: 30)))
    }

    @Test("degenerate pairs leave no coefficient to average")
    func noneMeasurable() {
        let estimate = Build.estimate(judges: 9, observations: 800, associations: [
            Build.association("a", coefficient: nil),
            Build.association("b", coefficient: nil)
        ])
        #expect(verdict(estimate) == .insufficient(.noPairMeasurable(pairs: 2)))
    }

    @Test("a coefficient without an interval is refused, and says what it needed")
    func noInterval() {
        let estimate = Build.estimate(judges: 9, observations: 800, associations: [
            Build.association("a", coefficient: 0.4, sample: 40)
        ])
        #expect(verdict(estimate) == .insufficient(.noIntervalAvailable(narrowestSample: 40, required: 4)))
    }

    @Test("an interval too wide to act on is refused even though it exists")
    func tooWide() throws {
        let estimate = Build.estimate(judges: 9, observations: 800, associations: [
            Build.association("a", coefficient: 0.1, interval: (-0.2)...0.4)
        ])
        guard case let .insufficient(ground) = verdict(estimate) else {
            Issue.record("expected a refusal")
            return
        }
        guard case let .intervalTooWide(width, limit) = ground else {
            Issue.record("expected an interval-width refusal")
            return
        }
        #expect(limit == 2.0)
        #expect(width > 2.0)
    }

    @Test("the thresholds can be moved, and carry their own reason when they are")
    func customised() {
        let loose = IntervalWidthPolicy(minimumObservations: 5, maximumIntervalWidth: 99, rationale: "loosened for a demo")
        let estimate = Build.estimate(judges: 9, observations: 6, associations: [
            Build.association("a", coefficient: 0.1, interval: (-0.2)...0.4)
        ])
        #expect(loose.evaluate(estimate) == .sufficient)
        #expect(loose.rationale == "loosened for a demo")
    }
}

@Suite("EstimationOutcome")
struct OutcomeTests {
    private var measured: EffectiveVoteEstimate {
        Build.estimate(judges: 9, observations: 800, associations: [
            Build.association("a", coefficient: 0.4, interval: 0.35...0.45)
        ])
    }

    @Test("a published outcome exposes its estimate and withholds no refusal")
    func published() throws {
        let outcome = EstimationOutcome.estimated(measured)
        #expect(outcome.estimate != nil)
        #expect(outcome.refusal == nil)
        #expect(outcome.publishedEffectiveVotes != nil)
        #expect(outcome.underlying.nominalJudges == 9)
        #expect(outcome.summary.contains("effective votes"))
        #expect(abs(try #require(outcome.publishedEffectiveVotes) - 9.0 / 4.2) < 1e-12)
    }

    @Test("a refusal carries the figure it declined to publish")
    func refusedWithFigure() {
        let refusal = EstimationRefusal(
            ground: .tooFewObservations(observed: 12, required: 30),
            policyName: "interval-width",
            policyRationale: "because",
            withheld: measured
        )
        let outcome = EstimationOutcome.refused(refusal)
        #expect(outcome.estimate == nil)
        #expect(outcome.refusal != nil)
        #expect(outcome.publishedEffectiveVotes == nil)
        #expect(outcome.underlying.nominalJudges == 9)
        #expect(refusal.withheldEffectiveVotes != nil)
        #expect(refusal.summary.contains("the withheld figure was"))
        #expect(outcome.summary.contains("refused"))
    }

    @Test("a refusal that never reached a figure says so instead of guessing one")
    func refusedWithoutFigure() {
        let refusal = EstimationRefusal(
            ground: .noPairMeasurable(pairs: 2),
            policyName: "interval-width",
            policyRationale: "because",
            withheld: Build.estimate(judges: 9, associations: [Build.association("a", coefficient: nil)])
        )
        #expect(refusal.withheldEffectiveVotes == nil)
        #expect(refusal.summary.contains("no figure was reached"))
    }
}
