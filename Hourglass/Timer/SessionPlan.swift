import Foundation

/// A block of focus time planned in advance, such as "2 hours": a number of focus sessions with the
/// usual breaks between them. Each session is still started by turning the hourglass over.
///
/// Progress counts completed focus sessions only, so picking a mode by hand or skipping a break
/// never throws it out of step. A skipped focus session doesn't count, as elsewhere.
struct SessionPlan: Codable, Equatable, Sendable {
    /// The lengths offered, in minutes.
    static let choices = [60, 90, 120, 180, 240]

    /// The length the user picked, in minutes. The plan itself may end a little earlier.
    let targetMinutes: Int
    /// Focus sessions that fit in `targetMinutes` with the current durations.
    private(set) var focusSessions: Int
    private(set) var focusDone = 0

    init(targetMinutes: Int, settings: PomodoroSettings) {
        self.targetMinutes = targetMinutes
        self.focusSessions = Self.focusSessions(fitting: targetMinutes, settings: settings)
    }

    var isComplete: Bool {
        focusDone >= focusSessions
    }

    /// Fits the plan to new durations, keeping the sessions already done.
    mutating func refit(to settings: PomodoroSettings) {
        focusSessions = max(Self.focusSessions(fitting: targetMinutes, settings: settings), focusDone)
    }

    mutating func recordFocus() {
        focusDone = min(focusDone + 1, focusSessions)
    }

    /// The plan's sessions in order: focus, break, focus, … ending on a focus session. Every
    /// `sessionsBeforeLongBreak`-th break is the long one, as in the timer.
    static func steps(focusSessions: Int, settings: PomodoroSettings) -> [SessionPhase] {
        guard focusSessions > 0 else { return [] }
        let round = settings.effectiveSessionsBeforeLongBreak
        var steps: [SessionPhase] = [.focus]
        for done in 1..<max(focusSessions, 1) {
            steps.append(done.isMultiple(of: round) ? .longBreak : .shortBreak)
            steps.append(.focus)
        }
        return steps
    }

    /// The most focus sessions (at least one) whose plan fits in `minutes`.
    static func focusSessions(fitting minutes: Int, settings: PomodoroSettings) -> Int {
        var count = 1
        while totalMinutes(of: steps(focusSessions: count + 1, settings: settings), settings: settings) <= minutes {
            count += 1
        }
        return count
    }

    static func totalMinutes(of steps: [SessionPhase], settings: PomodoroSettings) -> Int {
        steps.reduce(0) { $0 + settings.minutes(for: $1) }
    }

    func steps(settings: PomodoroSettings) -> [SessionPhase] {
        Self.steps(focusSessions: focusSessions, settings: settings)
    }

    /// Index into `steps` of the session the timer is on (or will start next): the next focus
    /// session, or the break after the last one done.
    func currentStep(phase: SessionPhase) -> Int {
        let nextFocus = 2 * focusDone
        let index = phase.isBreak ? nextFocus - 1 : nextFocus
        return index.clamped(to: 0...max(0, 2 * focusSessions - 2))
    }

    /// When the plan would end if every remaining session ran back to back from `now`.
    func finishDate(timer: PomodoroTimer, settings: PomodoroSettings, at now: Date) -> Date {
        guard !isComplete else { return now }
        let steps = steps(settings: settings)
        let current = currentStep(phase: timer.phase)
        let later = steps.dropFirst(current + 1).reduce(0) { $0 + settings.duration(for: $1) }
        // The session on the timer: its time left, or its full length if it's not the plan's own.
        let onTimer = steps[current] == timer.phase ? timer.remaining(at: now) : settings.duration(for: steps[current])
        return now.addingTimeInterval(onTimer + later)
    }

    /// Where the plan is, for the session on the timer: "Focus · 2 of 4", "Short break · 2 of 4 done".
    func progressLine(phase: SessionPhase) -> String {
        guard !isComplete else { return "All \(focusSessions) done" }
        let tag = phase.isBreak ? "\(focusDone) of \(focusSessions) done" : "\(focusDone + 1) of \(focusSessions)"
        return "\(phase.title) · \(tag)"
    }

    /// "2 h", "1.5 h", "1 h".
    static func label(minutes: Int) -> String {
        minutes.isMultiple(of: 60) ? "\(minutes / 60) h" : String(format: "%g h", Double(minutes) / 60)
    }
}
