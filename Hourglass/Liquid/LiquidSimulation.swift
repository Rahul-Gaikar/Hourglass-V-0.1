import Foundation

/// What the renderer needs to draw one frame of liquid.
struct LiquidFrame: Equatable, Sendable {
    static let still = LiquidFrame(angle: 0, waveAmplitude: 0, wavePhase: 0)

    /// Surface angle in screen space, in radians.
    var angle: Double
    /// Surface roughness, 0...1.
    var waveAmplitude: Double
    /// Drives the ripple animation, in radians.
    var wavePhase: Double
}

/// Per-frame liquid state. A reference type so the view can advance it while rendering
/// without triggering another SwiftUI update.
@MainActor
final class LiquidSimulation {
    private var model = SloshModel()
    private var lastDate: Date?

    /// `isLyingDown` lets the surface tilt all the way to the side of the bulbs (see `SloshModel.lyingDownAngle`).
    func advance(to date: Date, gravity: Gravity, reduceMotion: Bool, isLyingDown: Bool = false) -> LiquidFrame {
        defer { lastDate = date }
        let target = gravity.restingSurfaceAngle
        let limit = isLyingDown ? SloshModel.lyingDownAngle : SloshModel.maxAngle
        guard !reduceMotion else {
            model.settle(at: target, limit: limit)
            return LiquidFrame(angle: model.angle, waveAmplitude: 0, wavePhase: 0)
        }
        let elapsed = lastDate.map { date.timeIntervalSince($0) } ?? 0
        model.step(toward: target, seconds: elapsed, limit: limit)
        let wavePhase = (date.timeIntervalSinceReferenceDate * 3).truncatingRemainder(dividingBy: 2 * .pi)
        return LiquidFrame(angle: model.angle, waveAmplitude: model.waveAmplitude, wavePhase: wavePhase)
    }
}
