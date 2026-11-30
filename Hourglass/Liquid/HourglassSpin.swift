import CoreGraphics
import Foundation

/// Turning the hourglass over by hand: press and hold, then circle a finger around it.
///
/// While held, the glass follows the finger. Let go past a quarter turn and it finishes the half
/// turn on its own (the caller then starts the session); otherwise it springs back. The angle is
/// computed from time rather than left to a SwiftUI animation, so the liquid, which is drawn every
/// frame, always matches the glass.
struct HourglassSpin: Sendable {
    /// Past this the turn completes when released.
    static let commitAngle = Double.pi / 2
    /// Touches this close to the middle are ignored: there the angle swings wildly for tiny moves.
    static let deadZoneRadius: CGFloat = 32
    /// How long a full quarter turn takes to finish or spring back after letting go.
    static let quarterTurnDuration: TimeInterval = 0.35

    private struct Settle: Sendable {
        var from: Double
        var to: Double
        var start: Date
        var duration: TimeInterval
    }

    private var heldAngle = 0.0
    private var lastTouchAngle: Double?
    private var settle: Settle?

    var isHeld: Bool { lastTouchAngle != nil }

    /// Follows a finger at `touch`, turning around `centre`. Returns `true` while it's turned a full
    /// half turn; it stays there until `release`, which then starts the session without turning further.
    mutating func track(touch: CGPoint, around centre: CGPoint) -> Bool {
        let dx = touch.x - centre.x
        let dy = touch.y - centre.y
        guard hypot(dx, dy) >= Self.deadZoneRadius else { return false }
        // Clockwise on screen is positive, as with `rotationEffect`.
        let touchAngle = atan2(Double(dy), Double(dx))
        if let last = lastTouchAngle {
            heldAngle = (heldAngle + Self.shortestTurn(from: last, to: touchAngle)).clamped(to: -.pi ... .pi)
        }
        settle = nil
        lastTouchAngle = touchAngle
        return abs(heldAngle) >= .pi
    }

    /// Lets go. Returns how long until a completed turn finishes, or `nil` if it springs back.
    mutating func release(at now: Date) -> TimeInterval? {
        let completes = abs(heldAngle) >= Self.commitAngle
        let target = completes ? (heldAngle < 0 ? -Double.pi : .pi) : 0
        let duration = Self.quarterTurnDuration * abs(target - heldAngle) / Self.commitAngle
        settle = Settle(from: heldAngle, to: target, start: now, duration: duration)
        lastTouchAngle = nil
        heldAngle = 0
        return completes ? duration : nil
    }

    /// Turns the glass over by itself, as if spun (for the Start button). Returns how long it takes.
    mutating func turnOver(at now: Date) -> TimeInterval {
        let duration = Self.quarterTurnDuration * 2
        settle = Settle(from: 0, to: .pi, start: now, duration: duration)
        return duration
    }

    /// The glass's extra turn on screen at `now`, in radians (clockwise).
    func angle(at now: Date) -> Double {
        guard let settle else { return heldAngle }
        guard settle.duration > 0 else { return settle.to }
        let elapsed = (now.timeIntervalSince(settle.start) / settle.duration).clamped(to: 0...1)
        let eased = 1 - pow(1 - elapsed, 3)
        return settle.from + (settle.to - settle.from) * eased
    }

    /// The change from one angle to another, the short way round.
    private static func shortestTurn(from: Double, to: Double) -> Double {
        var turn = (to - from).truncatingRemainder(dividingBy: 2 * .pi)
        if turn > .pi { turn -= 2 * .pi }
        if turn < -.pi { turn += 2 * .pi }
        return turn
    }
}
