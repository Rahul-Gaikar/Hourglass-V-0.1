import CoreGraphics

/// Finds where a liquid surface sits in a vessel for any direction of gravity, keeping the
/// liquid's area fixed. This is what lets the liquid stay level, and slide from one end of a bulb to
/// the other, while the hourglass is spun.
///
/// Positions are measured along `down` (a unit vector): the liquid is everything with `p · down ≥ level`.
enum LiquidLevel {
    /// The level at which the part of `polygon` beyond it (along `down`) covers `fraction` of its area.
    /// `polygon` must not cross itself. It needn't be convex (the bulbs flare out of a rounded neck):
    /// clipping against one line can leave zero-width slivers, but they add no area.
    static func level(filling fraction: Double, of polygon: [CGPoint], down: CGVector) -> CGFloat {
        let depths = polygon.map { dot($0, down) }
        guard var shallow = depths.min(), var deep = depths.max() else { return 0 }
        let total = area(of: polygon)
        guard total > 0 else { return deep }
        let target = total * CGFloat(fraction.clamped(to: 0...1))
        // The submerged area shrinks as the level moves deeper, so bisect between the extremes.
        for _ in 0..<32 {
            let middle = (shallow + deep) / 2
            if submergedArea(of: polygon, down: down, level: middle) > target {
                shallow = middle
            } else {
                deep = middle
            }
        }
        return (shallow + deep) / 2
    }

    /// Area of the part of `polygon` with `p · down ≥ level`.
    static func submergedArea(of polygon: [CGPoint], down: CGVector, level: CGFloat) -> CGFloat {
        area(of: clip(polygon, down: down, level: level))
    }

    /// The part of a polygon on the deep side of the level (Sutherland–Hodgman against one edge).
    static func clip(_ polygon: [CGPoint], down: CGVector, level: CGFloat) -> [CGPoint] {
        guard var previous = polygon.last else { return [] }
        var result: [CGPoint] = []
        for point in polygon {
            let previousDepth = dot(previous, down) - level
            let depth = dot(point, down) - level
            if (previousDepth >= 0) != (depth >= 0) {
                let share = previousDepth / (previousDepth - depth)
                result.append(
                    CGPoint(
                        x: previous.x + (point.x - previous.x) * share,
                        y: previous.y + (point.y - previous.y) * share
                    ))
            }
            if depth >= 0 {
                result.append(point)
            }
            previous = point
        }
        return result
    }

    /// Unsigned area (shoelace formula).
    static func area(of polygon: [CGPoint]) -> CGFloat {
        guard var previous = polygon.last else { return 0 }
        var twiceArea: CGFloat = 0
        for point in polygon {
            twiceArea += previous.x * point.y - point.x * previous.y
            previous = point
        }
        return abs(twiceArea) / 2
    }

    static func dot(_ point: CGPoint, _ vector: CGVector) -> CGFloat {
        point.x * vector.dx + point.y * vector.dy
    }
}
