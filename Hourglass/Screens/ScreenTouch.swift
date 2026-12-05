import CoreGraphics
import Foundation

/// One finger on the screen, and what it turns out to be. The whole screen takes every gesture, so
/// this decides between them: hold still to get the glass ready to spin, drag sideways for a picker,
/// drag up for the card, or lift quickly for a tap.
///
/// A plain value with no actor isolation, so it can be unit-tested; the screen feeds it the finger's
/// movement and times the hold.
struct ScreenTouch: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        /// Still near where it landed, and not held long enough yet.
        case undecided
        /// Held still for `holdDuration`: the glass is ready to spin.
        case hold
        /// Moved mostly sideways: opens a picker.
        case swipe
        /// Moved up (towards the top of what the user is reading): pulls up the card.
        case pullUp
        /// Moved in a way that does nothing here (down, or a gesture that isn't available now).
        case ignored
    }

    /// How long to hold still before the glass is ready to spin.
    static let holdDuration: TimeInterval = 1.0
    /// When the ring starts drawing round the finger. Lifting before this is a tap.
    static let ringDelay: TimeInterval = 0.3
    /// How long the lens takes to grow in once it appears, and to grow out once it's full. The way
    /// out matches the glass drawing in (about 0.3 s), so the two read as one movement.
    static let ringFadeIn: TimeInterval = 0.25
    static let ringFadeOut: TimeInterval = 0.4
    /// The lens grows in from this size, and out to `ringOutScale` as the glass draws in.
    static let ringInScale = 0.5
    static let ringOutScale = 1.35
    /// Let go before the hold completes: the lens shrinks away over this long.
    static let ringExitDuration: TimeInterval = 0.2

    /// How the lens is drawn at one moment.
    struct RingLook: Equatable, Sendable {
        var progress: Double
        var opacity: Double
        var scale: Double
    }
    /// How far a finger can drift and still count as holding still.
    static let slop: CGFloat = 10
    /// A pull up this far (or flicked this far) opens the card; otherwise it drops back.
    static let pullUpOpenDistance: CGFloat = 100
    static let pullUpFlickDistance: CGFloat = 150

    let start: Date
    private(set) var kind: Kind = .undecided

    init(start: Date) {
        self.start = start
    }

    /// The finger has moved `across` (right is positive) and `up` (towards the top of what the user
    /// reads) since it landed. Decides what the touch is once it has moved past `slop`; after that,
    /// and once it's a hold, the decision stands.
    @discardableResult
    mutating func moved(across: CGFloat, up: CGFloat, canSwipe: Bool, canPullUp: Bool) -> Kind {
        guard kind == .undecided, hypot(across, up) > Self.slop else { return kind }
        if abs(across) > abs(up) * 1.2 {
            kind = canSwipe ? .swipe : .ignored
        } else if up > 0 {
            kind = canPullUp ? .pullUp : .ignored
        } else {
            kind = .ignored
        }
        return kind
    }

    /// The hold time has passed with the finger still: it's a hold, unless it already became something else.
    mutating func recogniseHold() {
        if kind == .undecided {
            kind = .hold
        }
    }

    /// Lifted without moving. A tap, if lifted before the ring appeared, or at any time when holding
    /// does nothing (during a session).
    func isTap(endedAt end: Date, canHold: Bool) -> Bool {
        kind == .undecided && (!canHold || end.timeIntervalSince(start) < Self.ringDelay)
    }

    /// How much of the ring is drawn after the finger has been down `elapsed` seconds: none until
    /// `ringDelay`, then filling to a full circle at `holdDuration`.
    static func ringProgress(heldFor elapsed: TimeInterval) -> Double {
        ((elapsed - ringDelay) / (holdDuration - ringDelay)).clamped(to: 0...1)
    }

    /// How far the lens has grown in, 0...1, eased out so it arrives softly.
    private static func appearance(heldFor elapsed: TimeInterval) -> Double {
        let t = ((elapsed - ringDelay) / ringFadeIn).clamped(to: 0...1)
        return 1 - pow(1 - t, 3)
    }

    /// How far the lens has grown out once the hold completes, 0...1, eased out like the glass.
    private static func departure(heldFor elapsed: TimeInterval) -> Double {
        let t = ((elapsed - holdDuration) / ringFadeOut).clamped(to: 0...1)
        return 1 - pow(1 - t, 2)
    }

    /// The lens's opacity: fades in as it grows in, stays while the rim fills, then fades as it grows
    /// out with the glass drawing in.
    static func ringOpacity(heldFor elapsed: TimeInterval) -> Double {
        appearance(heldFor: elapsed) * (1 - departure(heldFor: elapsed))
    }

    /// The lens's size: grows in from `ringInScale` to full size, then on out to `ringOutScale`.
    static func ringScale(heldFor elapsed: TimeInterval) -> Double {
        let growIn = ringInScale + (1 - ringInScale) * appearance(heldFor: elapsed)
        return growIn + (ringOutScale - 1) * departure(heldFor: elapsed)
    }

    /// The lens `elapsed` seconds after the finger landed. If the finger lifted `released` seconds in,
    /// before the hold completed, the lens stops filling and shrinks away from where it was. Lifted
    /// after it completed, it carries on growing out as usual.
    static func ring(heldFor elapsed: TimeInterval, releasedAfter released: TimeInterval? = nil) -> RingLook {
        guard let released, released < holdDuration else {
            return RingLook(
                progress: ringProgress(heldFor: elapsed),
                opacity: ringOpacity(heldFor: elapsed),
                scale: ringScale(heldFor: elapsed)
            )
        }
        let t = ((elapsed - released) / ringExitDuration).clamped(to: 0...1)
        let away = 1 - pow(1 - t, 2)
        return RingLook(
            progress: ringProgress(heldFor: released),
            opacity: ringOpacity(heldFor: released) * (1 - away),
            scale: ringScale(heldFor: released) * (1 - 0.3 * away)
        )
    }

    /// How long after the finger lifted (`released` seconds in) the lens is still on screen.
    static func ringLingers(releasedAfter released: TimeInterval) -> TimeInterval {
        released < holdDuration ? ringExitDuration : max(0, holdDuration + ringFadeOut - released)
    }

    /// Whether a pull up that's let go opens the card: far enough, or flicked.
    static func pullUpOpens(up: CGFloat, predictedUp: CGFloat) -> Bool {
        up > pullUpOpenDistance || predictedUp > pullUpFlickDistance
    }
}
