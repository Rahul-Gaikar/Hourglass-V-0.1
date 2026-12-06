import Foundation
import Testing

@testable import Hourglass

struct OnboardingTests {
    private let start = Date(timeIntervalSinceReferenceDate: 0)
    private let idle = PomodoroTimer()

    /// A focus session started at `start`.
    private var running: PomodoroTimer {
        var timer = PomodoroTimer()
        timer.start(at: start)
        return timer
    }

    private var paused: PomodoroTimer {
        var timer = running
        timer.pause(at: start.addingTimeInterval(18))
        return timer
    }

    private func at(_ seconds: TimeInterval) -> Date {
        start.addingTimeInterval(seconds)
    }

    private func welcomed(sessions: Int = 0) -> OnboardingProgress {
        var progress = OnboardingProgress()
        progress.finishWelcome()
        for _ in 0..<sessions { progress.recordSessionStart() }
        return progress
    }

    @Test func noHintsUntilTheWelcomeIsDone() {
        var progress = OnboardingProgress()
        progress.recordSessionStart()
        #expect(progress.hint(for: running, at: at(18)) == nil)
        #expect(progress.hint(for: idle, at: start) == nil)
    }

    @Test func theSessionHintShowsBrieflyEarlyInTheFirstSessions() {
        let progress = welcomed(sessions: 1)
        #expect(progress.hint(for: running, at: at(5)) == nil)
        #expect(progress.hint(for: running, at: at(18)) == .tapOrSwipeUp)
        #expect(progress.hint(for: running, at: at(60)) == nil)
        #expect(progress.hint(for: paused, at: at(18)) == nil)
        #expect(welcomed(sessions: 4).hint(for: running, at: at(18)) == nil)
    }

    @Test func usingAGestureRetiresItsHint() {
        var progress = welcomed(sessions: 1)
        progress.learn(.sessionCard)
        #expect(progress.hint(for: running, at: at(18)) == nil)
        progress.learn(.planCard)
        #expect(progress.hint(for: idle, at: start) == nil)
    }

    @Test func idleHintsComeOneAtATimeFromTheFirstScreen() {
        #expect(welcomed(sessions: 0).hint(for: idle, at: start) == .swipeUpForControls)
        #expect(welcomed(sessions: 1).hint(for: idle, at: start) == .swipeUpForControls)
        var progress = welcomed(sessions: 2)
        #expect(progress.hint(for: idle, at: start) == .swipeUpForControls)
        progress.learn(.planCard)
        #expect(progress.hint(for: idle, at: start) == .swipeForPickers)
        progress.learn(.picker)
        #expect(progress.hint(for: idle, at: start) == nil)
    }

    @Test func idleHintsStopAfterTheFirstFewSessions() {
        #expect(welcomed(sessions: 4).hint(for: idle, at: start) == .swipeForPickers)
        #expect(welcomed(sessions: 6).hint(for: idle, at: start) == nil)
    }

    @Test func theFlipIsSpelledOutUntilItsBeenUsed() {
        var progress = welcomed()
        #expect(progress.startLines.first == "Turn your phone over to start")
        progress.learn(.flip)
        #expect(progress.startLines == ["Hold and spin to start"])
    }

    @Test func theControlsNoteGoesOnceTheControlsHaveBeenPutAway() {
        var progress = welcomed()
        #expect(progress.showsControlsNote)
        progress.learn(.planCard)
        #expect(progress.showsControlsNote)
        progress.learn(.closedControls)
        #expect(!progress.showsControlsNote)
    }

    @Test func survivesARelaunch() {
        let name = "OnboardingTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        #expect(OnboardingProgress.load(from: defaults) == OnboardingProgress())
        var progress = welcomed(sessions: 2)
        progress.learn(.flip)
        progress.save(to: defaults)
        #expect(OnboardingProgress.load(from: defaults) == progress)
    }
}
