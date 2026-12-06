import Foundation

/// What the user has been shown and has tried, so each gesture is taught once, when it's useful,
/// and never again after it's been used.
///
/// The first launch shows a welcome card; after that, a single hint at a time appears over the glass
/// during the first few sessions. Saved as JSON in UserDefaults.
struct OnboardingProgress: Codable, Equatable, Sendable {
    private static let key = "onboardingProgress"

    /// Gestures that, once used, retire the hint that teaches them.
    enum Gesture: String, Codable, Sendable {
        /// Turned the phone over to start a session.
        case flip
        /// Opened the controls during a session.
        case sessionCard
        /// Opened the controls between sessions.
        case planCard
        /// Put the controls away again, so the note on how they work has been read.
        case closedControls
        /// Swiped a timer or mode wheel open.
        case picker
        /// Paused by laying the phone on its side.
        case sideways
    }

    enum Hint: Equatable, Sendable {
        /// During a session: the hidden time and controls.
        case tapOrSwipeUp
        /// Between sessions: the controls.
        case swipeUpForControls
        /// Between sessions: the timer and mode wheels.
        case swipeForPickers

        var text: String {
            switch self {
            case .tapOrSwipeUp: "Tap to see the time · Swipe up for controls"
            case .swipeUpForControls: "Swipe up for controls"
            case .swipeForPickers: "Swipe sideways to change the length or mode"
            }
        }

        var systemImage: String {
            switch self {
            case .tapOrSwipeUp: "hand.tap"
            case .swipeUpForControls: "chevron.up"
            case .swipeForPickers: "arrow.left.and.right"
            }
        }
    }

    /// How far into a session the session hint shows: long enough to have settled in, then gone.
    static let sessionHintWindow: ClosedRange<TimeInterval> = 15...23

    /// The welcome card has been dismissed.
    private(set) var hasWelcomed = false
    private(set) var learned: Set<Gesture> = []
    /// Sessions started since install, counting the current one.
    private(set) var sessionsStarted = 0

    mutating func finishWelcome() {
        hasWelcomed = true
    }

    mutating func learn(_ gesture: Gesture) {
        learned.insert(gesture)
    }

    mutating func recordSessionStart() {
        sessionsStarted += 1
    }

    func knows(_ gesture: Gesture) -> Bool {
        learned.contains(gesture)
    }

    /// The hint to show now, if any. Session hints show briefly in each of the first three sessions;
    /// idle ones on the screens between the first few sessions, one at a time.
    func hint(for timer: PomodoroTimer, at now: Date) -> Hint? {
        guard hasWelcomed else { return nil }
        if timer.isRunning {
            let elapsed = timer.phaseDuration - timer.remaining(at: now)
            guard !knows(.sessionCard), sessionsStarted <= 3, Self.sessionHintWindow.contains(elapsed) else {
                return nil
            }
            return .tapOrSwipeUp
        }
        guard timer.state == .idle else { return nil }
        if !knows(.planCard), sessionsStarted <= 3 {
            return .swipeUpForControls
        }
        if !knows(.picker), (2...5).contains(sessionsStarted) {
            return .swipeForPickers
        }
        return nil
    }

    /// Under the time between sessions: how to start one. The flip is spelled out until it's been used.
    var startLines: [String] {
        knows(.flip) ? ["Hold and spin to start"] : ["Turn your phone over to start", "or hold the glass and spin it"]
    }

    /// Over the controls, until they've been put away once: how they come and go.
    var showsControlsNote: Bool {
        !knows(.closedControls)
    }

    // MARK: - Saving

    static func load(from defaults: UserDefaults) -> OnboardingProgress {
        guard let data = defaults.data(forKey: key),
            let progress = try? JSONDecoder().decode(OnboardingProgress.self, from: data)
        else { return OnboardingProgress() }
        return progress
    }

    func save(to defaults: UserDefaults) {
        guard let data = try? JSONEncoder().encode(self) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
