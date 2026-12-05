import CoreGraphics
import Foundation
import Testing

@testable import Hourglass

struct HourglassProfileTests {
    private let profile = HourglassProfile()

    @Test func glassIsNarrowAtTheNeckAndWidestAtTheEnds() {
        #expect(profile.halfWidth(at: 0) == profile.neckHalfWidth)
        #expect(abs(profile.halfWidth(at: 1) - 1) < 1e-9)
        #expect(profile.halfWidth(at: 0.25) < profile.halfWidth(at: 0.75))
    }

    @Test func wallsRunStraightThroughARoundedNeck() {
        // Barely wider just past the neck: the walls meet it head-on rather than in a point.
        #expect(profile.halfWidth(at: 0.01) - profile.halfWidth(at: 0) < 0.002)
        // Then they curve away, opening faster the further out they go.
        let near = profile.halfWidth(at: 0.05) - profile.halfWidth(at: 0)
        let further = profile.halfWidth(at: 0.1) - profile.halfWidth(at: 0.05)
        #expect(further > near)
    }

    @Test func outlineIsOnePieceWithNothingAcrossTheNeck() {
        let rect = CGRect(x: 0, y: 0, width: 400, height: 800)
        let outline = profile.outline(in: rect)
        // The middle of the neck is inside the glass, not on a line drawn across it.
        #expect(outline.contains(CGPoint(x: rect.midX, y: rect.midY)))
        var subpaths = 0
        outline.cgPath.applyWithBlock { element in
            if element.pointee.type == .moveToPoint { subpaths += 1 }
        }
        #expect(subpaths == 1)
    }

    @Test func bulbsAreMirrorImages() {
        let rect = CGRect(x: 0, y: 0, width: 400, height: 800)
        let top = LiquidLevel.area(of: profile.bulbPolygon(.top, in: rect))
        let bottom = LiquidLevel.area(of: profile.bulbPolygon(.bottom, in: rect))
        #expect(top > 0)
        #expect(abs(top - bottom) < 1e-6)
    }
}

struct LiquidLevelTests {
    private let square = [
        CGPoint(x: 0, y: 0), CGPoint(x: 10, y: 0), CGPoint(x: 10, y: 10), CGPoint(x: 0, y: 10),
    ]
    private let down = CGVector(dx: 0, dy: 1)

    @Test func areaOfASquare() {
        #expect(LiquidLevel.area(of: square) == 100)
    }

    @Test func quarterFullSquareSitsAtThreeQuartersDepth() {
        let level = LiquidLevel.level(filling: 0.25, of: square, down: down)
        #expect(abs(level - 7.5) < 1e-3)
    }

    @Test(arguments: [0.0, 0.3, 1.0, 2.0, 3.14159])
    func liquidAreaIsTheSameAtAnyAngle(angle: Double) {
        let profile = HourglassProfile()
        let rect = CGRect(x: 0, y: 0, width: 400, height: 800)
        let bulb = profile.bulbPolygon(.bottom, in: rect)
        let tilted = CGVector(dx: -sin(angle), dy: cos(angle))
        let level = LiquidLevel.level(filling: 0.6, of: bulb, down: tilted)
        let submerged = LiquidLevel.submergedArea(of: bulb, down: tilted, level: level)
        let total = LiquidLevel.area(of: bulb)
        #expect(abs(submerged / total - 0.6) < 0.001)
    }

    @Test func turnedOverLiquidCollectsAtTheOtherEnd() {
        let profile = HourglassProfile()
        let rect = CGRect(x: 0, y: 0, width: 400, height: 800)
        let bulb = profile.bulbPolygon(.bottom, in: rect)
        let upright = LiquidLevel.level(filling: 0.5, of: bulb, down: down)
        let upsideDown = LiquidLevel.level(filling: 0.5, of: bulb, down: CGVector(dx: 0, dy: -1))
        // Upright the liquid lies against the far (bottom) end, turned over against the neck.
        #expect(upright > rect.midY)
        #expect(-upsideDown > rect.midY)
        // The neck end is narrower, so the same liquid stands taller there.
        #expect(-upsideDown - rect.midY > rect.maxY - upright)
    }

    @Test func emptyAndFullAreClamped() {
        #expect(LiquidLevel.level(filling: -1, of: square, down: down) >= 10 - 1e-3)
        #expect(LiquidLevel.level(filling: 2, of: square, down: down) <= 1e-3)
    }
}
