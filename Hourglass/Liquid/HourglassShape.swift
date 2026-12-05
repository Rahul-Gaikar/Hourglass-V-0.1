import SwiftUI

/// Which half of the hourglass.
enum Bulb: Sendable {
    case top
    case bottom
}

extension HourglassProfile {
    private static let pointsPerSide = 48

    /// Converts a bulb coordinate to a point in `rect`. `side` is -1 (left edge) to 1 (right edge).
    func point(t: Double, side: Double, bulb: Bulb, in rect: CGRect) -> CGPoint {
        let direction: CGFloat = bulb == .top ? -1 : 1
        return CGPoint(
            x: rect.midX + CGFloat(side * halfWidth(at: t)) * rect.width / 2,
            y: rect.midY + direction * CGFloat(t) * rect.height / 2
        )
    }

    /// One bulb as a polygon, closed across the neck: up its right wall from the neck, then back down
    /// the left. Used for the liquid; the glass itself is drawn with `outline(in:)`.
    func bulbPolygon(_ bulb: Bulb, in rect: CGRect) -> [CGPoint] {
        let samples = (0...Self.pointsPerSide).map { Double($0) / Double(Self.pointsPerSide) }
        return samples.map { point(t: $0, side: 1, bulb: bulb, in: rect) }
            + samples.reversed().map { point(t: $0, side: -1, bulb: bulb, in: rect) }
    }

    /// One closed bulb, from the neck out to its far end.
    func bulbPath(_ bulb: Bulb, in rect: CGRect) -> Path {
        Path { path in
            path.addLines(bulbPolygon(bulb, in: rect))
            path.closeSubpath()
        }
    }

    /// The whole glass as one piece: down the right wall from the top, through the neck, to the
    /// bottom, then back up the left. Nothing is drawn across the neck, so the liquid can pass.
    func outline(in rect: CGRect) -> Path {
        let samples = (0...Self.pointsPerSide).map { Double($0) / Double(Self.pointsPerSide) }
        let downTheRight =
            samples.reversed().map { point(t: $0, side: 1, bulb: .top, in: rect) }
            + samples.dropFirst().map { point(t: $0, side: 1, bulb: .bottom, in: rect) }
        let upTheLeft =
            samples.reversed().map { point(t: $0, side: -1, bulb: .bottom, in: rect) }
            + samples.dropFirst().map { point(t: $0, side: -1, bulb: .top, in: rect) }
        return Path { path in
            path.addLines(downTheRight + upTheLeft)
            path.closeSubpath()
        }
    }
}

/// The hourglass silhouette, used for the glass and for clipping.
struct HourglassShape: Shape {
    let profile: HourglassProfile

    nonisolated func path(in rect: CGRect) -> Path {
        profile.outline(in: rect)
    }
}
