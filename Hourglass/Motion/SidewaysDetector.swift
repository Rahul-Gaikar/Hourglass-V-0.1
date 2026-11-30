import Foundation

/// Recognises the phone being turned onto its side (landscape) and stood upright again, like laying
/// a real hourglass down to stop it.
///
/// Feed it gravity in the hourglass's current frame, so "upright" means the top bulb is on top.
/// Lying flat on a table is neither, so it changes nothing; held upside down isn't upright either.
struct SidewaysDetector: Sendable {
    enum Change: Equatable, Sendable {
        case turnedSideways
        case turnedUpright
    }

    /// How strongly gravity must point along an edge, in g.
    var threshold = 0.75
    /// How long the new position must be held, so a wobble doesn't count.
    var holdDuration: TimeInterval = 0.3

    private(set) var isSideways = false
    private var changingSince: Date?

    /// Returns a change exactly once each time the phone settles on its side or back upright.
    mutating func update(gravity: Gravity, at now: Date) -> Change? {
        let wantsChange =
            isSideways
            ? gravity.y < -threshold
            : abs(gravity.x) > threshold && abs(gravity.x) > abs(gravity.y)
        guard wantsChange else {
            changingSince = nil
            return nil
        }
        guard let since = changingSince else {
            changingSince = now
            return nil
        }
        guard now.timeIntervalSince(since) >= holdDuration else { return nil }
        changingSince = nil
        isSideways.toggle()
        return isSideways ? .turnedSideways : .turnedUpright
    }
}
