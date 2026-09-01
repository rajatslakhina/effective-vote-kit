import EffectiveVoteKit
import Foundation

@main
struct Demo {
    static func main() async {
        print("EffectiveVoteKit - how many independent votes a panel is actually carrying")
        print(String(repeating: "-", count: 76))

        let ledger = PanelLedger()
        let generated = Fixtures.history(items: 800)
        let accepted = await ledger.record(contentsOf: generated.observations)
        // Offer the first item a second time: a ledger that counted it twice would
        // inflate agreement between every pair of judges that ruled on it.
        await ledger.record(generated.observations[0])
        let history = await ledger.history
        let duplicates = await ledger.duplicatesRejected

        Panels.history(history)
        Out.line("")
        Out.kv("ledger accepted", "\(accepted), duplicates rejected: \(duplicates)")

        Panels.twoBases(history)
        Panels.recovery(history)

        let estimator = EffectiveVoteEstimator(basis: .errorAgreement)
        let audit = await ledger.audit(using: estimator)
        Panels.audit(audit)
        Panels.selectionTrap(audit, history: history)

        Panels.refusal(history)
        Panels.unmeasurable(history)
        Panels.declaredVersusMeasured(history)

        Out.rule("The one line worth keeping")
        Out.line("A panel's nominal size is a fact about its roster. Its effective size is a")
        Out.line("measurement, it is smaller, and it is smaller for reasons nobody wrote down.")
    }
}
