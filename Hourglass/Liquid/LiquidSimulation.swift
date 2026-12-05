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
    /// How far the surface rises (or dips, if negative) as the liquid trails the glass moving away or
    /// back, as a share of the glass's height (`DepthSlosh`).
    var heave: Double = 0
}

/// Per-frame liquid state. A reference type so the view can advance it while rendering
/// without triggering another SwiftUI update.
@MainActor
final class LiquidSimulation {
    private var model = SloshModel()
    private var depthSlosh = DepthSlosh()
    private var lastDate: Date?

    /// `isLyingDown` lets the surface tilt all the way to the side of the bulbs (see `SloshModel.lyingDownAngle`).
    /// `depth` is how far the glass has moved away from the viewer (0 at rest, 1 drawn in, ready to spin).
    func advance(
        to date: Date,
        gravity: Gravity,
        reduceMotion: Bool,
        isLyingDown: Bool = false,
        depth: Double = 0
    ) -> LiquidFrame {
        defer { lastDate = date }
        let target = gravity.restingSurfaceAngle
        let limit = isLyingDown ? SloshModel.lyingDownAngle : SloshModel.maxAngle
        guard !reduceMotion else {
            model.settle(at: target, limit: limit)
            depthSlosh.settle(atDepth: depth)
            return LiquidFrame(angle: model.angle, waveAmplitude: 0, wavePhase: 0)
        }
        let elapsed = lastDate.map { date.timeIntervalSince($0) } ?? 0
        model.step(toward: target, seconds: elapsed, limit: limit)
        depthSlosh.step(towardDepth: depth, seconds: elapsed)
        let wavePhase = (date.timeIntervalSinceReferenceDate * 3).truncatingRemainder(dividingBy: 2 * .pi)
        return LiquidFrame(
            angle: model.angle,
            waveAmplitude: max(model.waveAmplitude, depthSlosh.ripple),
            wavePhase: wavePhase,
            heave: depthSlosh.heave
        )
    }
}
