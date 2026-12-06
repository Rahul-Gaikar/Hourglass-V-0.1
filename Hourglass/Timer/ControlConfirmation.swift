import Foundation

/// Asks before Reset or Skip, every time during a session, so a single stray tap never throws away
/// a focus session or a break. The words say what would be lost.
struct ControlConfirmation: Equatable, Identifiable, Sendable {
    enum Action: Equatable, Sendable {
        case reset
        case skip
    }

    let action: Action
    let title: String
    let message: String
    let confirmTitle: String

    var id: Action {
        action
    }

    /// Reset puts the hourglass back as it was before this session: turning it over starts again.
    /// Nothing to ask between sessions.
    static func reset(_ timer: PomodoroTimer, at now: Date) -> ControlConfirmation? {
        guard timer.state != .idle else { return nil }
        let phase = timer.phase.title.lowercased()
        let minutes = Int((timer.phaseDuration - timer.remaining(at: now)) / 60)
        let turnOver = "Turn the hourglass over to start again."
        let message =
            timer.phase == .focus && minutes > 0
            ? "The \(minutes) min so far won't be saved. \(turnOver)"
            : turnOver
        return ControlConfirmation(
            action: .reset,
            title: "Reset this \(phase)?",
            message: message,
            confirmTitle: "Reset"
        )
    }

    /// Nothing to ask between sessions.
    static func skip(_ timer: PomodoroTimer, at now: Date) -> ControlConfirmation? {
        guard timer.state != .idle else { return nil }
        let next = timer.nextPhase
        let title = next == .focus ? "Skip to focus?" : "Skip to your \(next.title.lowercased())?"
        let message =
            timer.phase == .focus
            ? "This focus session won't be saved or count toward your long break."
            : "The rest of this break will be skipped."
        return ControlConfirmation(action: .skip, title: title, message: message, confirmTitle: "Skip")
    }
}
