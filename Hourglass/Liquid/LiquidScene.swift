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
        // The liquid trailing the glass as it moves away (or back) climbs (or slips down) the near wall.
        let heave = CGFloat(frame.heave) * rect.height
        let bottomPolygon = profile.bulbPolygon(.bottom, in: rect)
        let bottomLevel = LiquidLevel.level(filling: bottomShare, of: bottomPolygon, down: down) - heave

        let neck = CGPoint(x: rect.midX, y: rect.midY)
        var isPouring = false
        if topShare > 0 {
            let polygon = profile.bulbPolygon(.top, in: rect)
            let level = LiquidLevel.level(filling: topShare, of: polygon, down: down) - heave
            fill(polygon, level: level, down: down, ripple: ripple, in: rect, context: context)
            isPouring = isFlowing && LiquidStream.coversNeck(neck, level: level, down: down)
        }
        if isPouring {
            drawStream(
                from: neck, down: down, topShare: topShare, toLevel: bottomLevel, clippedTo: bottomPolygon,
                in: rect, context: context)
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

    /// The liquid pouring out of the neck into the bottom bulb: as wide as the opening where it
    /// leaves the top bulb, narrowing as it falls (see `LiquidStream`), and thinning out as the top runs dry.
    private func drawStream(
        from neck: CGPoint,
        down: CGVector,
        topShare: Double,
        toLevel level: CGFloat,
        clippedTo polygon: [CGPoint],
        in rect: CGRect,
        context: GraphicsContext
    ) {
        // Half-widths are fractions of the glass's widest half-width, which is half the rect.
        let neckWidth = CGFloat(profile.neckHalfWidth) * rect.width
        let startWidth =
            LiquidStream.opening(neckWidth: neckWidth, down: down) * CGFloat(LiquidStream.flow(topShare: topShare))
        // Overshoot a little so the stream disappears into the liquid rather than stopping at its surface.
        let length = max(0, level - LiquidLevel.dot(neck, down)) + 24
        let outline = LiquidStream.outline(from: neck, down: down, length: length, startWidth: startWidth)
        guard !outline.isEmpty else { return }

        var layer = context
        layer.clip(to: Path { $0.addLines(polygon) })
        let end = CGPoint(x: neck.x + down.dx * length, y: neck.y + down.dy * length)
        // Leaves in the colour of the deep liquid it comes from and lands in the colour of the
        // surface it falls into, so it joins both without a seam.
        layer.fill(
            Path { path in
                path.addLines(outline)
                path.closeSubpath()
            },
            with: .linearGradient(
                Gradient(colors: [palette.depth, palette.surface]),
                startPoint: neck,
                endPoint: end
            )
        )

        // A faint glint running down the middle, as light catches the falling liquid.
        guard startWidth >= 4 else { return }
        var glint = Path()
        glint.move(to: neck)
        glint.addLine(to: end)
        layer.stroke(glint, with: .color(.white.opacity(0.18)), lineWidth: 1)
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
