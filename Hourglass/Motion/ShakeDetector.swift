import Foundation

/// Recognises a deliberate shake: several sharp jolts close together, so a single bump, a flip or
/// setting the phone down doesn't count.
struct ShakeDetector: Sendable {
    /// Acceleration (beyond gravity) that counts as a jolt, in g.
    var threshold = 1.6
    /// The jolts must all land within this window.
    var window: TimeInterval = 0.8
    var requiredJolts = 3
    /// Quiet period after a shake, so one long shake is reported once.
    var cooldown: TimeInterval = 1.5

    private var jolts: [Date] = []
    private var wasAboveThreshold = false
    private var quietUntil: Date?

    /// Feed the size of the device's user acceleration. Returns `true` exactly once per shake.
    mutating func update(acceleration: Double, at now: Date) -> Bool {
        let isAbove = acceleration > threshold
        defer { wasAboveThreshold = isAbove }
        if let quietUntil, now < quietUntil { return false }
        // Count each jolt once, as it crosses the threshold.
        guard isAbove, !wasAboveThreshold else { return false }
        jolts = jolts.filter { now.timeIntervalSince($0) <= window } + [now]
        guard jolts.count >= requiredJolts else { return false }
        jolts = []
        quietUntil = now.addingTimeInterval(cooldown)
        return true
    }
}
