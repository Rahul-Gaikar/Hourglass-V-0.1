import Foundation
import Testing

@testable import Hourglass

struct ControlConfirmationTests {
    private let start = Date(timeIntervalSinceReferenceDate: 0)

    private func running(_ phase: SessionPhase = .focus) -> PomodoroTimer {
        var timer = PomodoroTimer()
        timer.select(phase)
        timer.start(at: start)
        return timer
    }

    @Test func resetAlwaysAsksInASession() {
        let early = ControlConfirmation.reset(running(), at: start.addingTimeInterval(10))
        #expect(early?.title == "Reset this focus?")
        #expect(early?.message == "Turn the hourglass over to start again.")

        let later = ControlConfirmation.reset(running(), at: start.addingTimeInterval(12 * 60 + 20))
        #expect(later?.message == "The 12 min so far won't be saved. Turn the hourglass over to start again.")
    }

    @Test func skipAlwaysAsksAndNamesWhatComesNext() {
        let focus = ControlConfirmation.skip(running(), at: start.addingTimeInterval(10))
        #expect(focus?.action == .skip)
        #expect(focus?.title == "Skip to your short break?")

        let shortBreak = ControlConfirmation.skip(running(.shortBreak), at: start.addingTimeInterval(10))
        #expect(shortBreak?.title == "Skip to focus?")
        #expect(shortBreak?.message == "The rest of this break will be skipped.")
    }

    @Test func breaksAskToo() {
        let confirmation = ControlConfirmation.reset(running(.shortBreak), at: start.addingTimeInterval(4 * 60))
        #expect(confirmation?.title == "Reset this short break?")
    }

    @Test func aPausedSessionStillAsks() {
        var timer = running()
        timer.pause(at: start.addingTimeInterval(3 * 60))
        #expect(ControlConfirmation.reset(timer, at: start.addingTimeInterval(60 * 60)) != nil)
        #expect(ControlConfirmation.skip(timer, at: start.addingTimeInterval(60 * 60)) != nil)
    }

    @Test func nothingIsAskedBetweenSessions() {
        let idle = PomodoroTimer()
        #expect(ControlConfirmation.reset(idle, at: start) == nil)
        #expect(ControlConfirmation.skip(idle, at: start) == nil)
    }
}
