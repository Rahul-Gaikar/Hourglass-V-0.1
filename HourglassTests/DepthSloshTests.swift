import Foundation
import Testing

@testable import Hourglass

struct DepthSloshTests {
    /// Steps a slosh at 60 fps towards `depth`, returning the lag after each frame.
    private func run(_ slosh: inout DepthSlosh, to depth: Double, seconds: Double) -> [Double] {
        (0..<Int(seconds * 60)).map { _ in
            slosh.step(towardDepth: depth, seconds: 1.0 / 60)
            return slosh.lag
        }
    }

    @Test func stillGlassStillLiquid() {
        var slosh = DepthSlosh()
        slosh.step(towardDepth: 0, seconds: 0)
        let lags = run(&slosh, to: 0, seconds: 1)
        #expect(lags.allSatisfy { $0 == 0 })
        #expect(slosh.heave == 0)
    }

    @Test func pushedAwayTheLiquidClimbsThenRocksBackAndSettles() {
        var slosh = DepthSlosh()
        slosh.step(towardDepth: 0, seconds: 0)
        // The glass draws in all at once: the liquid is left behind against the near wall.
        let lags = run(&slosh, to: 1, seconds: 4)
        #expect(lags.first! > 0)
        #expect(slosh.heave.magnitude < 0.001)
        // It overshoots (rocks back past level) at least once before settling.
        #expect(lags.contains { $0 < -0.05 })
        #expect(abs(lags.last!) < 0.01)
    }

    @Test func theRiseIsGentle() {
        var slosh = DepthSlosh()
        slosh.step(towardDepth: 0, seconds: 0)
        _ = run(&slosh, to: 1, seconds: 0.1)
        // At most a few percent of the glass's height, even for an instant push.
        #expect(slosh.heave > 0)
        #expect(slosh.heave <= DepthSlosh.heaveGain)
    }

    @Test func reduceMotionPutsItStraightBack() {
        var slosh = DepthSlosh()
        slosh.step(towardDepth: 0, seconds: 0)
        _ = run(&slosh, to: 1, seconds: 0.1)
        slosh.settle(atDepth: 1)
        #expect(slosh.lag == 0)
        #expect(slosh.ripple == 0)
    }
}
