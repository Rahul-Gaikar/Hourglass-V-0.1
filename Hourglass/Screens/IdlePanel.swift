import CoreGraphics

/// A picker opened by swiping across the idle hourglass. The glass slides aside to make room:
/// swiping right-to-left reveals the timer on the right, left-to-right reveals the modes on the left.
enum IdlePanel: Equatable, Sendable {
    case timer
    case mode

    /// Where the panel sits on the reveal axis: -1 timer, 0 closed, 1 mode.
    var reveal: Double {
        switch self {
        case .timer:
            -1
        case .mode:
            1
        }
    }
}

/// Pure maths for the swipe that opens and closes an `IdlePanel`.
///
/// "Reveal" runs from -1 (timer fully open) through 0 (closed) to 1 (mode fully open) and follows
/// the finger: a swipe of `distance` points moves it by 1.
enum PanelSwipe {
    /// How far the finger travels to open or close a panel completely, as a share of screen width.
    static let distanceShare: CGFloat = 0.55

    /// The reveal while a finger has dragged `translation` points from `open`.
    /// An open panel can only be closed by the swipe, never pushed across to the other one.
    static func reveal(from open: IdlePanel?, translation: CGFloat, distance: CGFloat) -> Double {
        guard distance > 0 else { return open?.reveal ?? 0 }
        let start = open?.reveal ?? 0
        let raw = start + Double(translation / distance)
        return raw.clamped(to: range(from: open))
    }

    /// Where a swipe lands when the finger lifts, judged on its predicted end so a flick counts.
    static func settle(from open: IdlePanel?, predictedTranslation: CGFloat, distance: CGFloat) -> IdlePanel? {
        let landing = reveal(from: open, translation: predictedTranslation, distance: distance)
        if landing <= -0.5 { return .timer }
        if landing >= 0.5 { return .mode }
        return nil
    }

    private static func range(from open: IdlePanel?) -> ClosedRange<Double> {
        switch open {
        case nil:
            -1...1
        case .timer:
            -1...0
        case .mode:
            0...1
        }
    }
}

/// Pure maths for a picker wheel: a fractional `position` (an index into its rows) that follows a
/// vertical drag, stretches a little past either end, and snaps to a whole row.
enum WheelMotion {
    /// The position while a finger has dragged `translation` points down from `start`.
    static func position(start: Double, translation: CGFloat, rowHeight: CGFloat, count: Int) -> Double {
        guard rowHeight > 0, count > 0 else { return start }
        let raw = start - Double(translation / rowHeight)
        let last = Double(count - 1)
        // Rubber-band past the ends instead of stopping dead.
        if raw < 0 { return -stretch(-raw) }
        if raw > last { return last + stretch(raw - last) }
        return raw
    }

    /// The row a drag settles on, from where the finger would have coasted to.
    static func settle(start: Double, predictedTranslation: CGFloat, rowHeight: CGFloat, count: Int) -> Int {
        guard count > 0 else { return 0 }
        let coasted = rowHeight > 0 ? start - Double(predictedTranslation / rowHeight) : start
        return Int(coasted.rounded()).clamped(to: 0...(count - 1))
    }

    private static func stretch(_ overshoot: Double) -> Double {
        0.6 * overshoot / (1 + overshoot)
    }
}
