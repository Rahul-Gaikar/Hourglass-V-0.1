import CoreGraphics
import Foundation

/// How the liquid pours through the neck, worked out like a real stream: it fills the whole opening
/// where it leaves the top bulb, then narrows as it speeds up on the way down.
///
/// Plain functions with no actor isolation, so they can run inside the renderer's `Canvas`.
enum LiquidStream {
    /// How far (in points) the stream falls before it has narrowed to about 70%. Smaller narrows faster.
    static let fallScale: CGFloat = 40
    /// Share of a bulb left in the top at which the pour starts thinning to a trickle.
    static let trickleShare = 0.02
    /// Narrower than this and the stream isn't drawn at all.
    static let minimumWidth: CGFloat = 1

    /// Width of the stream `distance` points below the neck. A falling stream speeds up, so the same
    /// flow fits in less room: its width goes as speed^-½, and speed grows with √(fall), so the width
    /// shrinks with the fourth root of how far it has fallen.
    static func width(startingAt startWidth: CGFloat, distance: CGFloat) -> CGFloat {
        startWidth * pow(1 + max(0, distance) / fallScale, -0.25)
    }

    /// How wide the opening looks to liquid falling along `down`: the neck is level in the glass,
    /// so tilting the glass shows the falling liquid less of it.
    static func opening(neckWidth: CGFloat, down: CGVector) -> CGFloat {
        neckWidth * abs(down.dy)
    }

    /// 1 while the top bulb has plenty left, falling to 0 as the last of it drains. Flow through an
    /// opening goes as the square root of the depth above it, so the pour thins sharply at the end.
    static func flow(topShare: Double) -> Double {
        (topShare / trickleShare).clamped(to: 0...1).squareRoot()
    }

    /// Whether the liquid in the top bulb covers the neck, so there's anything to pour. Tilt the glass
    /// far enough and the liquid slides away from the neck, and the pour stops.
    static func coversNeck(_ neck: CGPoint, level: CGFloat, down: CGVector) -> Bool {
        // A half-point of give, so a level that sits exactly on the neck still counts.
        LiquidLevel.dot(neck, down) >= level - 0.5
    }

    /// The stream as a closed outline: down one edge from the neck and back up the other, tapering
    /// as it goes. Empty if it would be too thin to see.
    static func outline(
        from neck: CGPoint,
        down: CGVector,
        length: CGFloat,
        startWidth: CGFloat,
        samples: Int = 24
    ) -> [CGPoint] {
        guard startWidth >= minimumWidth, length > 0, samples > 0 else { return [] }
        let across = CGVector(dx: down.dy, dy: -down.dx)
        let edge: (CGFloat) -> [CGPoint] = { side in
            (0...samples).map { index in
                let distance = length * CGFloat(index) / CGFloat(samples)
                let half = width(startingAt: startWidth, distance: distance) / 2
                return CGPoint(
                    x: neck.x + down.dx * distance + across.dx * half * side,
                    y: neck.y + down.dy * distance + across.dy * half * side
                )
            }
        }
        return edge(1) + edge(-1).reversed()
    }
}
