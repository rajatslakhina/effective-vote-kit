import Foundation

/// A confidence interval on a correlation, via the Fisher z transform.
///
/// The transform is what makes an interval on a bounded, skewed statistic
/// behave, and its cost is a sample-size floor: the standard error is
/// `1 / sqrt(n - 3)`, so fewer than four usable items produces no interval at
/// all rather than a wide one. That refusal is the point — an estimate from
/// three items should not be handed out wearing error bars.
public enum FisherInterval {
    /// Items below which no interval is produced.
    public static let minimumSample = 4

    /// Two-sided 95% z multiplier.
    public static let defaultZ = 1.959_964

    /// A correlation of exactly +/-1 has an infinite z. It is pulled just inside
    /// the boundary so the interval stays finite, which widens it slightly
    /// rather than discarding a real observation.
    static let boundaryClamp = 0.999_999

    public static func interval(
        r: Double,
        sampleSize: Int,
        z: Double = defaultZ
    ) -> ClosedRange<Double>? {
        guard sampleSize >= minimumSample else { return nil }
        let clamped = min(max(r, -boundaryClamp), boundaryClamp)
        let centre = atanh(clamped)
        let standardError = 1 / (Double(sampleSize - 3)).squareRoot()
        let lower = tanh(centre - z * standardError)
        let upper = tanh(centre + z * standardError)
        return min(max(lower, -1), 1)...min(max(upper, -1), 1)
    }
}
