import Foundation

/// The hourglass silhouette, in unit coordinates.
///
/// Each bulb is measured by `t`: 0 at the neck, 1 at the bulb's far end (top of the top bulb,
/// bottom of the bottom bulb). Half-widths are fractions of the glass's widest half-width.
/// Where the liquid sits is worked out on the drawn shape by `LiquidLevel`, so it holds at any angle.
struct HourglassProfile: Sendable {
    static let standard = HourglassProfile()

    /// Half-width of the neck, as a fraction of the widest point.
    let neckHalfWidth: Double
    /// Share of one bulb's volume that is liquid.
    let fillRatio: Double

    init(neckHalfWidth: Double = 0.05, fillRatio: Double = 0.75) {
        self.neckHalfWidth = neckHalfWidth.clamped(to: 0.01...0.5)
        self.fillRatio = fillRatio.clamped(to: 0.05...0.95)
    }

    /// The neck for a session of `minutes`: the longer the session, the narrower the neck, so the
    /// liquid looks like it trickles through more slowly. 25 minutes gives the classic neck.
    /// Fractional minutes are allowed so the glass can follow a picker mid-drag.
    static func neckHalfWidth(forMinutes minutes: Double) -> Double {
        let minutes = max(minutes, 0.5)
        return (0.05 * pow(25 / minutes, 0.6)).clamped(to: 0.018...0.2)
    }

    /// How softly the waist curves, as a share of one bulb's height: roughly how far from the neck the
    /// walls turn from running straight through it to opening out into the bulb.
    static let waistRoundness = 0.1

    /// Narrow at the neck, opening into a rounded bulb that is widest (and flat-walled) at its far end.
    /// The walls run straight through the neck and curve smoothly away from it, like blown glass,
    /// rather than meeting at a point.
    func halfWidth(at t: Double) -> Double {
        let t = t.clamped(to: 0...1)
        // A hyperbola: flat at the neck, close to `t` itself a little way out, and 1 at the far end.
        let r = Self.waistRoundness
        let rounded = ((t * t + r * r).squareRoot() - r) / ((1 + r * r).squareRoot() - r)
        let opening = 1 - pow(1 - rounded, 2.4)
        return neckHalfWidth + (1 - neckHalfWidth) * opening
    }
}
