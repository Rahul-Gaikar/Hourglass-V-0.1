import Foundation
import Testing

@testable import Hourglass

struct SidewaysDetectorTests {
    private let start = Date(timeIntervalSinceReferenceDate: 0)
    private let rightEdgeDown = Gravity(x: 0.98, y: -0.1)
    private let leftEdgeDown = Gravity(x: -0.98, y: 0.05)

    /// Feeds `gravity` every 50 ms for `seconds` and returns the changes reported.
    private func feed(
        _ detector: inout SidewaysDetector,
        _ gravity: Gravity,
        from: TimeInterval,
        for seconds: TimeInterval
    ) -> [SidewaysDetector.Change] {
        stride(from: from, through: from + seconds, by: 0.05).compactMap {
            detector.update(gravity: gravity, at: start.addingTimeInterval($0))
        }
    }

    @Test func layingThePhoneOnEitherSideIsReportedOnceAfterTheHold() {
        for side in [rightEdgeDown, leftEdgeDown] {
            var detector = SidewaysDetector()
            #expect(feed(&detector, side, from: 0, for: 0.2).isEmpty)
            #expect(feed(&detector, side, from: 0.25, for: 2) == [.turnedSideways])
            #expect(detector.isSideways)
        }
    }

    @Test func aBriefTipDoesNotCount() {
        var detector = SidewaysDetector()
        _ = feed(&detector, rightEdgeDown, from: 0, for: 0.15)
        _ = feed(&detector, .upright, from: 0.2, for: 0.1)
        #expect(feed(&detector, rightEdgeDown, from: 0.35, for: 0.2).isEmpty)
    }

    @Test func standingItUprightAgainIsReported() {
        var detector = SidewaysDetector()
        _ = feed(&detector, rightEdgeDown, from: 0, for: 1)
        #expect(feed(&detector, .upright, from: 1.05, for: 1) == [.turnedUpright])
        #expect(!detector.isSideways)
    }

    @Test func lyingFlatOrUpsideDownIsNotUpright() {
        var detector = SidewaysDetector()
        _ = feed(&detector, rightEdgeDown, from: 0, for: 1)
        #expect(feed(&detector, Gravity(x: 0.05, y: -0.05), from: 1.05, for: 1).isEmpty)
        #expect(feed(&detector, Gravity(x: 0, y: 1), from: 2.1, for: 1).isEmpty)
        #expect(detector.isSideways)
    }

    @Test func lyingFlatIsNotSideways() {
        var detector = SidewaysDetector()
        #expect(feed(&detector, Gravity(x: 0.1, y: 0.05), from: 0, for: 2).isEmpty)
    }
}

struct SkipTests {
    private let now = Date(timeIntervalSinceReferenceDate: 0)

    @Test func skippingFocusGoesToTheBreakWithoutCountingTheSession() {
        var timer = PomodoroTimer()
        timer.start(at: now)
        timer.skip()
        #expect(timer.phase == .shortBreak)
        #expect(timer.state == .idle)
        #expect(timer.completedFocusSessions == 0)
    }

    @Test func skippingABreakGoesBackToFocus() {
        var timer = PomodoroTimer()
        timer.select(.shortBreak)
        timer.start(at: now)
        timer.pause(at: now.addingTimeInterval(10))
        timer.skip()
        #expect(timer.phase == .focus)
        #expect(timer.state == .idle)
    }

    @Test func skippingTheLastFocusOfARoundGoesToTheLongBreakAndStartsAFreshRound() {
        var settings = PomodoroSettings()
        settings.sessionsBeforeLongBreak = 2
        var timer = PomodoroTimer(settings: settings)
        timer.start(at: now)
        timer.completeIfFinished(at: now.addingTimeInterval(settings.duration(for: .focus)))
        timer.start(at: now)
        timer.skip()  // The short break.
        timer.start(at: now)
        timer.skip()
        #expect(timer.phase == .longBreak)
        #expect(timer.completedFocusSessions == 0)
    }

    @Test func skippingDoesNothingBetweenSessions() {
        var timer = PomodoroTimer()
        timer.skip()
        #expect(timer.phase == .focus)
    }
}

@MainActor
struct SessionControlTests {
    private func makeModel(history: FakeHistory? = nil) -> TimerModel {
        let name = "SessionControlTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return TimerModel(
            defaults: defaults,
            notifier: FakeNotifier(),
            liveActivity: FakeLiveActivity(),
            history: history
        )
    }

    private let now = Date(timeIntervalSinceReferenceDate: 0)

    @Test func pauseAndResumeOnlyActInTheRightState() {
        let model = makeModel()
        model.resume(at: now)
        #expect(model.timer.state == .idle)
        model.toggle(at: now)
        model.pause(at: now.addingTimeInterval(60))
        #expect(model.timer.state == .paused(remaining: 24 * 60))
        model.pause(at: now.addingTimeInterval(120))
        #expect(model.timer.state == .paused(remaining: 24 * 60))
        model.resume(at: now.addingTimeInterval(120))
        #expect(model.timer.state == .running(endDate: now.addingTimeInterval(120 + 24 * 60)))
    }

    @Test func resetPutsTheSessionBackWithoutRecordingIt() {
        let history = FakeHistory()
        let model = makeModel(history: history)
        model.toggle(at: now)
        model.pause(at: now.addingTimeInterval(300))
        model.reset(at: now.addingTimeInterval(400))
        // Back to the same mode, waiting to be turned over again.
        #expect(model.timer.state == .idle)
        #expect(model.timer.phase == .focus)
        #expect(history.recorded.isEmpty)
    }

    @Test func skipEndsTheSessionWithoutRecordingIt() {
        let history = FakeHistory()
        let model = makeModel(history: history)
        model.toggle(at: now)
        model.skip(at: now.addingTimeInterval(60))
        #expect(model.timer.phase == .shortBreak)
        #expect(model.timer.state == .idle)
        #expect(history.recorded.isEmpty)
    }
}

struct TodayLineTests {
    @Test func describesTodaysFocus() {
        #expect(HistorySummary.todayLine(sessionCount: 0, focusMinutes: 0) == "No sessions yet")
        #expect(HistorySummary.todayLine(sessionCount: 1, focusMinutes: 25) == "1 session · 25m focused")
        #expect(HistorySummary.todayLine(sessionCount: 3, focusMinutes: 75) == "3 sessions · 1h 15m focused")
        #expect(HistorySummary.todayLine(sessionCount: 4, focusMinutes: 120) == "4 sessions · 2h focused")
    }
}

struct LyingDownLiquidTests {
    @Test func theSurfaceTiltsAllTheWayOnlyWhenAllowed() {
        var upright = SloshModel()
        var lying = SloshModel()
        for _ in 0..<600 {
            upright.step(toward: -.pi / 2, seconds: 1.0 / 60)
            lying.step(toward: -.pi / 2, seconds: 1.0 / 60, limit: SloshModel.lyingDownAngle)
        }
        #expect(abs(upright.angle + SloshModel.maxAngle) < 0.001)
        #expect(abs(lying.angle + .pi / 2) < 0.001)
    }
}
