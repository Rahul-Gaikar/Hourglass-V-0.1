import Foundation

/// A number that glides towards a target instead of jumping, advanced once per frame.
///
/// Exponential easing: it covers the same share of the remaining gap every `timeConstant`
/// seconds, whatever the frame rate, so it follows a finger closely and settles softly.
struct EasedValue: Sendable {
    private(set) var value: Double
    private var lastDate: Date?
    let timeConstant: TimeInterval

    init(_ value: Double, timeConstant: TimeInterval = 0.12) {
        self.value = value
        self.timeConstant = timeConstant
    }

    mutating func advance(toward target: Double, at date: Date, instantly: Bool = false) -> Double {
        defer { lastDate = date }
        guard !instantly, timeConstant > 0 else {
            value = target
            return value
        }
        // The first frame only starts the clock.
        guard let lastDate else { return value }
        let elapsed = max(0, date.timeIntervalSince(lastDate))
        value += (target - value) * (1 - exp(-elapsed / timeConstant))
        return value
    }
}

/// A number that follows its target like a critically damped spring: it starts gently, speeds up,
/// and settles without overshooting. Smoother than `EasedValue` for things that should feel physical.
struct SpringValue: Sendable {
    private(set) var value: Double
    private var velocity = 0.0
    private var lastDate: Date?
    /// Stiffness, in radians per second. Higher settles faster (about 4.7 / `stiffness` seconds to 99%).
    let stiffness: Double

    init(_ value: Double, stiffness: Double = 16) {
        self.value = value
        self.stiffness = stiffness
    }

    mutating func advance(toward target: Double, at date: Date, instantly: Bool = false) -> Double {
        defer { lastDate = date }
        guard !instantly else {
            value = target
            velocity = 0
            return value
        }
        guard let lastDate else { return value }
        // Small fixed steps keep the integration stable through dropped frames.
        var remaining = min(max(0, date.timeIntervalSince(lastDate)), 0.1)
        while remaining > 0 {
            let step = min(remaining, 1.0 / 240)
            let acceleration = -stiffness * stiffness * (value - target) - 2 * stiffness * velocity
            velocity += acceleration * step
            value += velocity * step
            remaining -= step
        }
        return value
    }
}

/// What `GlassTuning` hands the renderer for one frame.
struct GlassLook: Sendable {
    var neckHalfWidth: Double
    /// Position in `SessionPhase.pickerOrder`; fractional while blending between two colours.
    var palettePosition: Double
    /// 0 at rest, 1 while held ready to spin (the glass draws in from the screen edges).
    var readiness: Double
}

/// The parts of the glass that glide towards the user's choices rather than jumping: neck width,
/// liquid colour, and the ready-to-spin shrink. Advanced once per frame inside the `TimelineView`,
/// so nothing here goes through a SwiftUI animation that could leak into the glass's rotation.
/// A reference type so the view can advance it while rendering without triggering another update.
@MainActor
final class GlassTuning {
    private var neck: EasedValue?
    private var colour: EasedValue?
    private var readiness: SpringValue?

    func advance(
        neckTarget: Double,
        colourTarget: Double,
        readinessTarget: Double,
        at date: Date,
        reduceMotion: Bool
    ) -> GlassLook {
        // The first frame starts at the target rather than gliding in from nowhere.
        var neck = self.neck ?? EasedValue(neckTarget)
        var colour = self.colour ?? EasedValue(colourTarget, timeConstant: 0.18)
        var readiness = self.readiness ?? SpringValue(readinessTarget)
        let look = GlassLook(
            neckHalfWidth: neck.advance(toward: neckTarget, at: date, instantly: reduceMotion),
            palettePosition: colour.advance(toward: colourTarget, at: date, instantly: reduceMotion),
            // Kept even with Reduce Motion: it's a small, smooth size change and the cue matters.
            readiness: readiness.advance(toward: readinessTarget, at: date)
        )
        self.neck = neck
        self.colour = colour
        self.readiness = readiness
        return look
    }
}
