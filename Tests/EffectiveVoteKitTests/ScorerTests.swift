import Foundation
import Testing
@testable import EffectiveVoteKit

/// A scorer that always declines, used to reach the branch where a table could
/// have carried a coefficient and the scorer still produced none.
struct SilentScorer: AssociationScorer {
    let name = "silent"
    func coefficient(for table: ContingencyTable) -> Double? { nil }
}

@Suite("PhiCoefficientScorer")
struct PhiTests {
    private let scorer = PhiCoefficientScorer()

    @Test("phi on a hand-checkable table")
    func known() {
        let table = ContingencyTable(bothTrue: 3, leftOnly: 1, rightOnly: 1, bothFalse: 3)
        let value = try? #require(scorer.coefficient(for: table))
        #expect(abs((value ?? 0) - 0.5) < 1e-12)
        #expect(scorer.name == "phi")
    }

    @Test("perfect agreement is 1 and perfect disagreement is -1")
    func extremes() {
        #expect(scorer.coefficient(for: ContingencyTable(bothTrue: 4, leftOnly: 0, rightOnly: 0, bothFalse: 4)) == 1)
        #expect(scorer.coefficient(for: ContingencyTable(bothTrue: 0, leftOnly: 4, rightOnly: 4, bothFalse: 0)) == -1)
    }

    @Test("an empty or degenerate table gets no coefficient, not a zero")
    func refusals() {
        #expect(scorer.coefficient(for: ContingencyTable(pairs: [])) == nil)
        #expect(scorer.coefficient(for: ContingencyTable(bothTrue: 4, leftOnly: 4, rightOnly: 0, bothFalse: 0)) == nil)
    }
}

@Suite("CohensKappaScorer")
struct KappaTests {
    private let scorer = CohensKappaScorer()

    @Test("kappa and phi separate when the base rates are unequal")
    func divergesFromPhi() {
        let table = ContingencyTable(bothTrue: 5, leftOnly: 0, rightOnly: 3, bothFalse: 2)
        let kappa = try? #require(scorer.coefficient(for: table))
        let phi = try? #require(PhiCoefficientScorer().coefficient(for: table))
        #expect(abs((kappa ?? 0) - 0.4) < 1e-12)
        #expect(abs((phi ?? 0) - 0.5) < 1e-12)
        #expect(scorer.name == "kappa")
    }

    @Test("kappa refuses the same tables phi refuses")
    func refusals() {
        #expect(scorer.coefficient(for: ContingencyTable(pairs: [])) == nil)
        #expect(scorer.coefficient(for: ContingencyTable(bothTrue: 0, leftOnly: 0, rightOnly: 3, bothFalse: 3)) == nil)
    }
}

@Suite("FisherInterval")
struct FisherTests {
    @Test("below four usable items there is no interval at all")
    func floor() {
        #expect(FisherInterval.interval(r: 0.5, sampleSize: 3) == nil)
        #expect(FisherInterval.interval(r: 0.5, sampleSize: 4) != nil)
        #expect(FisherInterval.minimumSample == 4)
    }

    @Test("the interval brackets the point estimate and narrows with more data")
    func bracketing() throws {
        let small = try #require(FisherInterval.interval(r: 0.5, sampleSize: 10))
        let large = try #require(FisherInterval.interval(r: 0.5, sampleSize: 400))
        #expect(small.contains(0.5))
        #expect(large.contains(0.5))
        #expect((large.upperBound - large.lowerBound) < (small.upperBound - small.lowerBound))
    }

    @Test("a perfect correlation is pulled just inside the boundary rather than dropped")
    func boundary() throws {
        let positive = try #require(FisherInterval.interval(r: 1.0, sampleSize: 20))
        #expect(positive.upperBound <= 1)
        #expect(positive.lowerBound > 0.99)
        let negative = try #require(FisherInterval.interval(r: -1.0, sampleSize: 20))
        #expect(negative.lowerBound >= -1)
        #expect(negative.upperBound < -0.99)
    }
}

@Suite("PairwiseAssociation")
struct AssociationTests {
    private func association(
        coefficient: Double?,
        table: ContingencyTable,
        interval: ClosedRange<Double>? = nil
    ) -> PairwiseAssociation {
        PairwiseAssociation(
            pair: JudgePair("a", "b"),
            basis: .errorAgreement,
            scorerName: "phi",
            table: table,
            coefficient: coefficient,
            interval: interval
        )
    }

    @Test("a measured pair reports its sample, width and summary")
    func measured() {
        let item = association(
            coefficient: 0.5,
            table: ContingencyTable(bothTrue: 3, leftOnly: 1, rightOnly: 1, bothFalse: 3),
            interval: 0.1...0.8
        )
        #expect(item.isMeasured)
        #expect(item.sampleSize == 8)
        #expect(item.unmeasurableReason == nil)
        #expect(abs((item.intervalWidth ?? 0) - 0.7) < 1e-12)
        #expect(item.summary.contains("0.5000"))
        #expect(item.summary.contains("[0.1000, 0.8000]"))
    }

    @Test("a measured pair with no interval says what it would need")
    func measuredWithoutInterval() {
        let item = association(
            coefficient: 0.5,
            table: ContingencyTable(bothTrue: 1, leftOnly: 1, rightOnly: 0, bothFalse: 1)
        )
        #expect(item.intervalWidth == nil)
        #expect(item.summary.contains("needs 4 items"))
    }

    @Test("each way of being unmeasurable names itself")
    func unmeasurable() {
        let empty = association(coefficient: nil, table: ContingencyTable(pairs: []))
        #expect(empty.unmeasurableReason == "no item had a usable indicator from both judges")
        #expect(!empty.isMeasured)
        #expect(empty.summary.contains("unmeasurable"))

        let flat = association(
            coefficient: nil,
            table: ContingencyTable(bothTrue: 0, leftOnly: 0, rightOnly: 2, bothFalse: 2)
        )
        #expect(flat.unmeasurableReason?.contains("never varied across 4 items") == true)

        let declined = association(
            coefficient: nil,
            table: ContingencyTable(bothTrue: 2, leftOnly: 2, rightOnly: 2, bothFalse: 2)
        )
        #expect(declined.unmeasurableReason?.contains("no coefficient for a table") == true)
    }

    @Test("a silent scorer reaches the declined branch through the estimator")
    func silentScorer() {
        let estimator = EffectiveVoteEstimator(scorer: SilentScorer(), basis: .errorAgreement)
        let result = estimator.associate(JudgePair("a", "b"), in: Fixture.paired(count: 30))
        #expect(!result.isMeasured)
        #expect(result.unmeasurableReason?.contains("no coefficient for a table") == true)
    }
}
