import EffectiveVoteKit
import Foundation

enum Out {
    static func rule(_ title: String) {
        print("")
        print("== \(title) " + String(repeating: "=", count: max(0, 66 - title.count)))
    }

    static func kv(_ key: String, _ value: String) {
        print("  \(key.padding(toLength: 28, withPad: " ", startingAt: 0)) \(value)")
    }

    static func line(_ text: String) { print("  \(text)") }

    static func num(_ value: Double, _ places: Int = 4) -> String {
        String(format: "%.\(places)f", value)
    }
}

enum Panels {
    static func history(_ history: ObservationHistory) {
        Out.rule("1. The panel, and what it was asked")
        let roster = history.judges.map(\.description).joined(separator: ", ")
        Out.kv("judges", "\(history.judges.count) in 3 families: \(roster)")
        Out.kv("items", "\(history.count), all labelled: \(history.labelledCount)")
        Out.kv("pivotal (margin 1)", "\(history.pivotalCount) of \(history.count)")
        Out.kv("pairs to measure", "\(history.pairs.count)")
        Out.line("")
        Out.line("first four items, one column per judge (+ affirm, - deny, . abstain):")
        for observation in history.observations.prefix(4) {
            Out.line("  \(observation.line)  truth \(observation.truth?.symbol ?? "?")  margin \(observation.margin)")
        }
    }

    static func twoBases(_ history: ObservationHistory) {
        Out.rule("2. Two bases, two numbers, and they are not interchangeable")
        for basis in CorrelationBasis.allCases {
            let estimator = EffectiveVoteEstimator(basis: basis)
            let estimate = estimator.estimate(history, stratum: .all)
            let mean = estimate.meanAssociation.map { Out.num($0) } ?? "n/a"
            let votes = estimate.effectiveVotes.map { Out.num($0, 2) } ?? "n/a"
            Out.kv(basis.rawValue, "mean phi \(mean) -> \(votes) effective votes  (\(basis.summary))")
        }
        Out.line("")
        Out.line("Votes agree far more than mistakes do, because judges agree on easy items")
        Out.line("whether or not they share a failure mode. Only the second number bears on")
        Out.line("how much independent information the panel is actually carrying.")
    }

    static func recovery(_ history: ObservationHistory) {
        Out.rule("3. Does it recover the structure that was planted?")
        let estimator = EffectiveVoteEstimator(basis: .errorAgreement)
        let estimate = estimator.estimate(history, stratum: .all)
        let within = estimate.measuredAssociations.filter { Panel.sharesFamily($0.pair) }
        let across = estimate.measuredAssociations.filter { !Panel.sharesFamily($0.pair) }
        func mean(_ items: [PairwiseAssociation]) -> Double {
            let values = items.compactMap(\.coefficient)
            return values.reduce(0, +) / Double(values.count)
        }
        Out.kv("same family (\(within.count) pairs)", "mean phi \(Out.num(mean(within)))  <- planted as dependent")
        Out.kv("cross family (\(across.count) pairs)", "mean phi \(Out.num(mean(across)))  <- planted as independent")
        Out.line("")
        Out.line("Cross-family pairs do not come out at zero, and that is correct rather than")
        Out.line("noise: every family shares the item's difficulty, so hard items make all nine")
        Out.line("judges wrong together. Shared inputs are dependence nobody declared.")
        Out.line("")
        let worst = estimate.measuredAssociations.max { lhs, rhs in
            (lhs.coefficient ?? 0) < (rhs.coefficient ?? 0)
        }
        if let worst {
            Out.line("most entangled pair -> \(worst.summary)")
        }
    }

    static func audit(_ audit: PanelAudit) {
        Out.rule("4. The audit: two populations, kept apart")
        for line in audit.lines {
            Out.line(line)
        }
        Out.line("")
        Out.kv("pivotal share", Out.num(audit.pivotalShare * 100, 1) + "% of decisions one vote could flip")
        Out.kv("is it a finding?", audit.comparison.isFinding ? "yes" : "no")
    }

    static func selectionTrap(_ audit: PanelAudit, history: ObservationHistory) {
        Out.rule("5. Why the pivotal number moved, and why that is not good news")
        let overall = audit.overall.underlying
        let pivotal = audit.pivotal.underlying
        Out.kv("mean phi, all items", overall.meanAssociation.map { Out.num($0) } ?? "n/a")
        Out.kv("mean phi, pivotal only", pivotal.meanAssociation.map { Out.num($0) } ?? "n/a")
        Out.kv("pivotal items", "\(pivotal.observationCount) of \(overall.observationCount)")
        Out.line("")
        Out.line("Nothing about the judges changed between those two rows. Selecting items where")
        Out.line("the vote came down to one is selecting on the sum of the very votes being")
        Out.line("correlated - a collider - and conditioning on it drags measured correlation")
        Out.line("down on its own.")
        Out.line("")
        Out.line("The strict policy refused to publish the pivotal side at all:")
        Out.line("  \(audit.pivotal.summary)")
        Out.line("")
        Out.line("Loosening the interval limit purely to see the comparison the strict policy")
        Out.line("withheld - this is a demonstration, not a recommendation:")
        let loose = EffectiveVoteEstimator(
            basis: .errorAgreement,
            policy: IntervalWidthPolicy(
                maximumIntervalWidth: 12,
                rationale: "deliberately loosened so the comparison can be shown at all"
            )
        )
        let loosened = loose.audit(history)
        Out.line("  \(loosened.comparison.summary)")
        Out.line("")
        Out.line("That is the null direction. A collider can produce it with no change in any")
        Out.line("judge, so it is not evidence the panel is healthier where decisions are close.")
        Out.line("Only the opposite sign would have survived, and the library will only call it")
        Out.line("a finding in that case.")
        Out.line("")
        let share = Double(pivotal.observationCount) / Double(max(overall.observationCount, 1))
        Out.line(String(
            format: "The cost is the real result here: pivotal decisions are %.1f%% of the corpus,",
            share * 100
        ))
        Out.line(String(
            format: "so a margin-stratified estimate needs roughly %.0fx the items to reach the same",
            1 / max(share, 0.0001)
        ))
        Out.line("precision. Measuring dependence where it matters is not free, and a report that")
        Out.line("quotes one aggregate number is quietly hiding that bill.")
    }

    static func refusal(_ history: ObservationHistory) {
        Out.rule("6. A history too thin to carry the estimate")
        let thin = ObservationHistory(Array(history.observations.prefix(12)))
        let estimator = EffectiveVoteEstimator(basis: .errorAgreement)
        let outcome = estimator.outcome(thin, stratum: .all)
        Out.kv("items offered", "\(thin.count)")
        Out.line(outcome.summary)
        if let refusal = outcome.refusal {
            Out.line("")
            Out.kv("ground", refusal.ground.detail)
            Out.kv("policy rationale", refusal.policyRationale)
            Out.line("")
            Out.line("The refusal carries the figure it would not publish. A caller told only")
            Out.line("'not enough data' cannot tell a panel that is probably fine from one that is")
            Out.line("probably collapsed, and that is the thing it needs in order to decide")
            Out.line("whether collecting more items is worth the money.")
        }
    }

    static func unmeasurable(_ history: ObservationHistory) {
        Out.rule("7. Pairs that cannot be measured, and the blind spot is per basis")
        struct Case {
            let label: String
            let history: ObservationHistory
            let note: String
        }
        let cases = [
            Case(
                label: "always-yes (never varies)",
                history: Fixtures.withConstantJudge(history),
                note: "affirms every time, so its votes have no variance"
            ),
            Case(
                label: "never-wrong (never errs)",
                history: Fixtures.withInfallibleJudge(history),
                note: "is right every time, so its mistakes have no variance"
            )
        ]
        for item in cases {
            Out.line("")
            Out.line("added \(item.label) - \(item.note)")
            for basis in CorrelationBasis.allCases {
                let estimate = EffectiveVoteEstimator(basis: basis).estimate(item.history, stratum: .all)
                let votes = estimate.effectiveVotes.map { Out.num($0, 2) } ?? "n/a"
                Out.kv("  \(basis.rawValue)",
                       "\(estimate.unmeasurablePairs.count) of \(estimate.associations.count) pairs "
                        + "unmeasurable, \(votes) effective votes over \(estimate.nominalJudges) judges")
            }
        }
        let constant = EffectiveVoteEstimator(basis: .verdictAgreement)
            .estimate(Fixtures.withConstantJudge(history), stratum: .all)
        if let sample = constant.unmeasurablePairs.first {
            Out.line("")
            Out.line("example -> \(sample.summary)")
        }
        Out.line("")
        Out.line("The two bases have opposite blind spots and neither is the safe default. A judge")
        Out.line("that always says yes is undefined against votes but perfectly measurable against")
        Out.line("mistakes, because its errors are just the label inverted. A judge that is never")
        Out.line("wrong is the mirror image. Scoring either as 0.0 would read as independence and")
        Out.line("would raise the effective-vote count by adding a judge carrying no information.")
    }

    static func declaredVersusMeasured(_ history: ObservationHistory) {
        Out.rule("8. What was declared, against what happened")
        let estimator = EffectiveVoteEstimator(basis: .errorAgreement)
        let estimate = estimator.estimate(history, stratum: .all)
        let discrepancies = estimate.discrepancies(against: Fixtures.declaredStrengths())
            .sorted { $0.excess > $1.excess }
        let inconsistent = discrepancies.filter { $0.declarationIsConsistent == false }
        Out.kv("declarations tested", "\(discrepancies.count)")
        Out.kv("outside the interval", "\(inconsistent.count)")
        Out.line("")
        Out.line("three largest under-declarations:")
        for item in discrepancies.prefix(3) {
            Out.line("  \(item.summary)")
        }
        Out.line("")
        Out.line("three where the declaration held up best:")
        for item in discrepancies.suffix(3).reversed() {
            Out.line("  \(item.summary)")
        }
        Out.line("")
        Out.line("A declaration and a measurement are claims about different things - a mechanism")
        Out.line("and an outcome - so neither field overwrites the other. Pairs nobody declared")
        Out.line("are skipped rather than scored as declared-independent.")
    }
}
