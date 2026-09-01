# EffectiveVoteKit

A panel of nine LLM judges is counted as nine. What it carries is smaller, and
this package measures how much smaller from the panel's own history instead of
asking you to assume it.

The number is the standard design effect on the mean pairwise correlation
between judges:

```
effectiveVotes = k / (1 + (k - 1) * meanCorrelation)
```

Nine judges at a mean error correlation of 0.44 come out near two. That result
is [in the literature](https://arxiv.org/abs/2605.29800); the point of this
package is that you can reproduce it on your own panel, with an interval, and be
refused when your history cannot support it.

![architecture](Screenshots/architecture.svg)

## Why it exists

Two packages in this ecosystem already reason about judges that are secretly the
same judge. `SourceIndependenceKit` counts voices. `SignalDependenceKit` holds a
graph of dependence edges whose strengths a caller **declares**: same retriever,
call it 0.6. Both are useful and both take the hardest number in the system on
faith.

A declaration is a claim about a mechanism. What a panel actually did is a
different claim, and only one of them can be checked. This package makes the
second one.

In the demo, an architecture review's declarations are held against 800 measured
decisions. Thirty of thirty-six fall outside the measured interval. Every
same-family declaration is roughly right. Every cross-family declaration says
0.00 and measures a mean of 0.2156, because all three families share the
item's difficulty and hard items make the whole panel wrong together. Shared
inputs are dependence nobody wrote down, and a declared graph cannot find them
by construction.

## The position: there is no single number

`PanelAudit` has no `effectiveVotes` property and will not get one.

It reports two outcomes, over two populations, kept apart: every decision, and
the decisions that came down to a single vote. Those are different quantities.
The first answers "is my panel as independent as its roster suggests". The
second is the only one that bears on whether another judge would have changed an
answer, because [a decision no single vote can flip cannot be
improved](https://arxiv.org/abs/2608.06940) by adding one.

Collapsing them into one figure is the specific mistake the type is shaped to
prevent. An aggregate that improves while every flippable decision stays exactly
as correlated as it was reads as progress and is not.

## The trap in the second number

Selecting the one-vote-margin subset means conditioning on the sum of the votes
being nearly fixed, and the votes are the very things being correlated. That is
a collider. Conditioning on it drags measured correlation down whether or not
any real dependence changed.

The demo shows it happening. Mean error correlation over all 800 items is
`0.3197`. Over the 76 pivotal items it is `-0.1113`. Nothing about the judges
changed between those two rows.

So the comparison is one-sided, and `StratumComparison` enforces that rather
than leaving it to the reader:

| Case | Meaning |
|---|---|
| `withinSelectionEffect` | The pivotal subset looks *more* independent. Selection alone produces this. It is the null result. |
| `dependenceSurvivesSelection` | The pivotal subset looks *less* independent. A collider cannot manufacture this direction, so it stands as a finding. |
| `notComputable` | One side was refused. Subtracting a published number from a withheld one gives a figure with no meaning. |

Only the second is reported as a finding.

The other half of that result is a bill. Pivotal decisions were 9.5% of the
corpus, so a margin-stratified estimate needs roughly eleven times the items to
reach the same precision. At 800 items the default policy still refuses the
pivotal side, because its interval spans 3.98 effective votes. Measuring
dependence where it matters is not free, and a report quoting one aggregate
number is hiding that cost rather than paying it.

## Two bases, opposite blind spots

`CorrelationBasis` picks what the coefficient is measured between, and neither
option is the safe default.

- `verdictAgreement` correlates "said affirm". Always computable. Runs high
  because judges agree on easy items whether or not they share a failure mode.
  In the demo it reads `0.5260`, or 1.73 effective votes.
- `errorAgreement` correlates "got it wrong". Needs labels. This is the quantity
  that governs how much information the panel carries. In the demo it reads
  `0.3197`, or 2.53 effective votes.

Asking for the second on an unlabelled history is not silently downgraded to the
first. Items with no label drop out, and the surviving count travels on the
result.

The blind spots are mirror images. A judge that always says yes has no variance
in its votes, so it is undefined against `verdictAgreement` — but perfectly
measurable against `errorAgreement`, because its mistakes are just the label
inverted. A judge that is never wrong is the other way round. Both are reported
as unmeasurable with the reason attached, never as `0.0`, because zero reads as
independence and would raise the effective-vote count by adding a judge carrying
no information.

## Refusals carry the number they withheld

`EstimationRefusal` holds the estimate it declined to publish.

A caller told only "not enough data" cannot tell a panel that is probably fine
from one that is probably collapsed, and that difference is exactly what it
needs in order to decide whether collecting more items is worth the money. So
the withheld figure travels with the refusal, and `publishedEffectiveVotes` is
the accessor that returns `nil` when the policy said no. Acting on a withheld
number takes a deliberate reach into `underlying`.

`IntervalWidthPolicy` carries its own `rationale` string, so no threshold in a
report is anonymous.

## Install

```swift
.package(url: "https://github.com/rajatslakhina/effective-vote-kit.git", from: "1.0.0")
```

## Usage

```swift
import EffectiveVoteKit

let ledger = PanelLedger()
await ledger.record(
    PanelObservation(
        id: "ticket-4821",
        verdicts: ["gpt-panel-a": .affirm, "gpt-panel-b": .affirm, "claude-panel": .deny],
        truth: .affirm
    )
)

let audit = await ledger.audit(using: EffectiveVoteEstimator(basis: .errorAgreement))

if let votes = audit.overall.publishedEffectiveVotes {
    print("panel carries \(votes) independent votes")
} else if let refusal = audit.overall.refusal {
    print(refusal.summary)   // includes the figure it would not publish
}

if audit.comparison.isFinding {
    print(audit.comparison.summary)
}
```

Feeding measurements back to a declared graph:

```swift
let estimate = EffectiveVoteEstimator().estimate(history, stratum: .all)
for gap in estimate.discrepancies(against: declaredStrengths)
    where gap.declarationIsConsistent == false {
    print(gap.summary)
}
```

Pairs nobody declared are skipped rather than defaulted to zero. An absent
declaration means nobody made a claim, and scoring it as "declared independent"
would manufacture a discrepancy out of a silence.

## Design

Everything arguable is injected.

| Protocol | Decides | Ships |
|---|---|---|
| `AssociationScorer` | which coefficient | `PhiCoefficientScorer`, `CohensKappaScorer` |
| `PowerPolicy` | what counts as enough evidence | `IntervalWidthPolicy` |

`CorrelationBasis` and `MarginStratum` are enums rather than protocols because
both are closed sets whose members have to be reasoned about together.

`PanelLedger` is an actor. A panel is measured over time from concurrent
decisions and the history has to stay one consistent sequence while that
happens. It records; it does not judge. An identifier already present is
rejected rather than appended, because the same decision counted twice inflates
agreement between every pair of judges that ruled on it.

Scorers are pure functions of a `ContingencyTable`, which is why they can be
swapped without touching the code that walks a history.

## Interval

`FisherInterval` uses the z transform, whose standard error is `1 / sqrt(n - 3)`.
Fewer than four usable items produces no interval at all rather than a very wide
one.

Bounds are averaged across pairs rather than pooled. That is the interval you
would get if every pairwise estimate moved together, and pairs sharing a judge
do move together, so it is the conservative choice. Pooling them as independent
would narrow it by a factor nothing here justifies.

A mean correlation below zero is floored before the arithmetic, capping the
result at the nominal count. A panel that disagrees more than chance would is
genuinely useful, but the design effect's behaviour below zero is an
extrapolation this package will not publish.

## Demo

```bash
swift run EffectiveVoteDemo
```

Eight panels over a synthetic nine-judge panel with a planted family structure,
so the estimator can be checked against a known answer. Same-family pairs are
planted as dependent and measure `0.6318`. Cross-family pairs are planted as
independent and measure `0.2156`, which is correct rather than noise.

![demo output](Screenshots/demo-output.svg)

## Gates

![gates](Screenshots/gates.svg)

Every figure below was produced by the named tool on a clean build, not by
inspection.

| Gate | Result |
|---|---|
| `swift build` | 0 warnings, 0 errors |
| `swift test` | 74 tests in 20 suites, 0 failures |
| `llvm-cov report` | 100.00% regions, functions and lines, all 18 library files |
| `swiftlint --strict` (0.63.2) | 0 violations in 22 files |

The four lint violations that did land were fixed rather than suppressed: two
large tuples became named structs and two long lines were wrapped. No rule was
disabled and no limit was raised.

Five unreachable branches were removed during the coverage pass rather than
excluded from it. Two were `guard` clauses in the scorers that a non-degenerate
contingency table makes impossible, and three were `??` autoclosures whose right
side no input could reach.

## Where it sits

Built to compose with
[ProviderGatewayKit](https://github.com/rajatslakhina/foundation-model-provider-gateway).
`JudgeIdentity` is deliberately string-backed and `ExpressibleByStringLiteral`
so a judge named here can be handed to `SignalDependenceKit`'s
`DependenceOrigin` without a translation layer. The two packages answer
different questions about the same set of names.

## Licence

MIT.
