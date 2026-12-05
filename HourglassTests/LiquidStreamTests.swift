import CoreGraphics
import Foundation
import Testing

@testable import Hourglass

struct LiquidStreamTests {
    private let down = CGVector(dx: 0, dy: 1)
    private let neck = CGPoint(x: 200, y: 400)

    @Test func leavesTheNeckAtFullWidthAndNarrowsAsItFalls() {
        #expect(LiquidStream.width(startingAt: 20, distance: 0) == 20)
        let widths = [10.0, 50, 150, 400].map { LiquidStream.width(startingAt: 20, distance: $0) }
        #expect(zip(widths, widths.dropFirst()).allSatisfy { $0 > $1 })
        // Narrows, but never pinches off.
        #expect(widths.last! > 8)
    }

    @Test func fillsTheWholeOpeningUprightAndLessOfItTilted() {
        #expect(LiquidStream.opening(neckWidth: 20, down: down) == 20)
        let tilted = CGVector(dx: sin(0.5), dy: cos(0.5))
        let opening = LiquidStream.opening(neckWidth: 20, down: tilted)
        #expect(opening < 20)
        #expect(opening > 15)
    }

    @Test func thinsToATrickleAsTheTopRunsDry() {
        #expect(LiquidStream.flow(topShare: 0.5) == 1)
        #expect(LiquidStream.flow(topShare: LiquidStream.trickleShare) == 1)
        let late = LiquidStream.flow(topShare: LiquidStream.trickleShare / 4)
        #expect(abs(late - 0.5) < 1e-9)
        #expect(LiquidStream.flow(topShare: 0) == 0)
    }

    @Test func poursOnlyWhileLiquidCoversTheNeck() {
        // Liquid is everything at or beyond the level along `down`.
        #expect(LiquidStream.coversNeck(neck, level: 300, down: down))
        #expect(LiquidStream.coversNeck(neck, level: 400, down: down))
        #expect(!LiquidStream.coversNeck(neck, level: 420, down: down))
    }

    @Test func outlineStartsAcrossTheNeckAndTapers() {
        let outline = LiquidStream.outline(from: neck, down: down, length: 300, startWidth: 20, samples: 10)
        #expect(outline.count == 22)
        // First and last points sit either side of the neck, a full width apart.
        #expect(abs(outline.first!.x - outline.last!.x - 20) < 1e-9)
        #expect(outline.first!.y == neck.y)
        // The far end is narrower.
        let farRight = outline[10]
        let farLeft = outline[11]
        #expect(farRight.x - farLeft.x < 20)
        #expect(farRight.y == neck.y + 300)
    }

    @Test func tooThinToSeeDrawsNothing() {
        #expect(LiquidStream.outline(from: neck, down: down, length: 300, startWidth: 0.5).isEmpty)
        #expect(LiquidStream.outline(from: neck, down: down, length: 0, startWidth: 20).isEmpty)
    }
}
