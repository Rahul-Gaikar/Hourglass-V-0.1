import SwiftUI

/// Draws one frame of liquid. A plain value with no actor isolation, so it can render inside a `Canvas`.
struct LiquidScene: Sendable {
    let progress: Double
    let isFlowing: Bool
    let palette: LiquidPalette
    let frame: LiquidFrame
    let profile: HourglassProfile

    /// How far the vessel is turned on screen beyond its usual frame, in radians (clockwise), while
    /// it's being spun. The liquid stays level with the real world, so it turns the other way inside it.
    var spin: Double = 0

    private static let surfaceSamples = 48

    func draw(in context: inout GraphicsContext, size: CGSize) {
        let rect = CGRect(origin: .zero, size: size)
        guard rect.width > 0, rect.height > 0 else { return }

        let down = downDirection
        let ripple = CGFloat(frame.waveAmplitude) * rect.width * 0.02
        let topShare = profile.fillRatio * (1 - progress.clamped(to: 0...1))
        let bottomShare = profile.fillRatio * progress.clamped(to: 0...1)
        let bottomPolygon = profile.bulbPolygon(.bottom, in: rect)
        let bottomLevel = LiquidLevel.level(filling: bottomShare, of: bottomPolygon, down: down)

        if topShare > 0 {
            let polygon = profile.bulbPolygon(.top, in: rect)
            let level = LiquidLevel.level(filling: topShare, of: polygon, down: down)
            fill(polygon, level: level, down: down, ripple: ripple, in: rect, context: context)
        }
        if isFlowing, topShare > 0 {
            drawStream(down: down, toLevel: bottomLevel, clippedTo: bottomPolygon, in: rect, context: context)
        }
        if bottomShare > 0 {
            // The falling stream keeps the bottom surface gently disturbed.
            let splash: CGFloat = isFlowing ? 1.5 : 0
            fill(bottomPolygon, level: bottomLevel, down: down, ripple: ripple + splash, in: rect, context: context)
        }
    }

    /// Which way the liquid falls, in the vessel's own drawing coordinates (y down).
    private var downDirection: CGVector {
        // Perpendicular to the sloshing surface, then undone by however far the vessel is spun.
        // Kept in `Double` throughout: mixing in `CGFloat` makes `sin`/`cos` ambiguous.
        let levelX = -sin(frame.angle)
        let levelY = cos(frame.angle)
        let turn = -spin
        return CGVector(
            dx: levelX * cos(turn) - levelY * sin(turn),
            dy: levelX * sin(turn) + levelY * cos(turn)
        )
    }

    private func fill(
        _ polygon: [CGPoint],
        level: CGFloat,
        down: CGVector,
        ripple: CGFloat,
        in rect: CGRect,
        context: GraphicsContext
    ) {
        var layer = context
        layer.clip(to: Path { $0.addLines(polygon) })

        let surface = surfacePoints(level: level, down: down, ripple: ripple, in: rect)
        guard let first = surface.first, let last = surface.last else { return }
        let reach = CGVector(dx: down.dx * rect.height * 2, dy: down.dy * rect.height * 2)

        var body = Path()
        body.addLines(surface)
        body.addLine(to: CGPoint(x: last.x + reach.dx, y: last.y + reach.dy))
        body.addLine(to: CGPoint(x: first.x + reach.dx, y: first.y + reach.dy))
        body.closeSubpath()

        let surfaceCentre = pointOnLevel(level, down: down, in: rect)
        let deepest = polygon.map { LiquidLevel.dot($0, down) }.max() ?? level
        let depth = max(1, deepest - level)
        layer.fill(
            body,
            with: .linearGradient(
                Gradient(colors: [palette.surface, palette.depth]),
                startPoint: surfaceCentre,
                endPoint: CGPoint(x: surfaceCentre.x + down.dx * depth, y: surfaceCentre.y + down.dy * depth)
            )
        )

        var highlight = Path()
        highlight.addLines(surface)
        layer.stroke(highlight, with: .color(.white.opacity(0.45)), lineWidth: 1.5)
    }

    /// A thin stream falling from the neck along gravity into the bottom bulb.
    private func drawStream(
        down: CGVector,
        toLevel level: CGFloat,
        clippedTo polygon: [CGPoint],
        in rect: CGRect,
        context: GraphicsContext
    ) {
        var layer = context
        layer.clip(to: Path { $0.addLines(polygon) })

        let neck = CGPoint(x: rect.midX, y: rect.midY)
        // Overshoot a little so the stream disappears into the liquid rather than stopping at its surface.
        let length = max(0, level - LiquidLevel.dot(neck, down)) + 24
        let end = CGPoint(x: neck.x + down.dx * length, y: neck.y + down.dy * length)

        var stream = Path()
        stream.move(to: neck)
        stream.addLine(to: end)
        layer.stroke(
            stream,
            with: .linearGradient(
                Gradient(colors: [palette.surface, palette.depth]),
                startPoint: neck,
                endPoint: end
            ),
            style: StrokeStyle(lineWidth: max(2, CGFloat(profile.neckHalfWidth) * rect.width * 0.6), lineCap: .round)
        )
    }

    /// The point on the surface closest to the middle of the glass.
    private func pointOnLevel(_ level: CGFloat, down: CGVector, in rect: CGRect) -> CGPoint {
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        let offset = level - LiquidLevel.dot(centre, down)
        return CGPoint(x: centre.x + down.dx * offset, y: centre.y + down.dy * offset)
    }

    /// The (rippling) surface line, long enough to cross the glass at any angle.
    private func surfacePoints(level: CGFloat, down: CGVector, ripple: CGFloat, in rect: CGRect) -> [CGPoint] {
        let centre = pointOnLevel(level, down: down, in: rect)
        let across = CGVector(dx: down.dy, dy: -down.dx)
        let halfSpan = max(rect.width, rect.height)
        return (0...Self.surfaceSamples).map { index in
            let distance = -halfSpan + 2 * halfSpan * CGFloat(index) / CGFloat(Self.surfaceSamples)
            let wave = ripple * CGFloat(sin(Double(distance / rect.width) * 4 * .pi + frame.wavePhase))
            return CGPoint(
                x: centre.x + across.dx * distance + down.dx * wave,
                y: centre.y + across.dy * distance + down.dy * wave
            )
        }
    }
}
