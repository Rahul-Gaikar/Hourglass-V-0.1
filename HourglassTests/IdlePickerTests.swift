import CoreGraphics
import Foundation
import Testing

@testable import Hourglass

struct PanelSwipeTests {
    private let distance: CGFloat = 200

    @Test func swipingRightToLeftRevealsTheTimer() {
        #expect(PanelSwipe.reveal(from: nil, translation: -100, distance: distance) == -0.5)
        #expect(PanelSwipe.settle(from: nil, predictedTranslation: -150, distance: distance) == .timer)
    }

    @Test func swipingLeftToRightRevealsTheModes() {
        #expect(PanelSwipe.reveal(from: nil, translation: 100, distance: distance) == 0.5)
        #expect(PanelSwipe.settle(from: nil, predictedTranslation: 150, distance: distance) == .mode)
    }

    @Test func aShortSwipeSpringsBackClosed() {
        #expect(PanelSwipe.settle(from: nil, predictedTranslation: -60, distance: distance) == nil)
    }

    @Test func revealNeverPassesFullyOpen() {
        #expect(PanelSwipe.reveal(from: nil, translation: -900, distance: distance) == -1)
        #expect(PanelSwipe.reveal(from: nil, translation: 900, distance: distance) == 1)
    }

    @Test func anOpenPanelClosesButCannotBePushedAcross() {
        #expect(PanelSwipe.reveal(from: .timer, translation: 900, distance: distance) == 0)
        #expect(PanelSwipe.settle(from: .timer, predictedTranslation: 900, distance: distance) == nil)
        #expect(PanelSwipe.reveal(from: .mode, translation: -900, distance: distance) == 0)
        #expect(PanelSwipe.settle(from: .mode, predictedTranslation: -50, distance: distance) == .mode)
    }
}

struct WheelMotionTests {
    @Test func draggingUpMovesToLaterRows() {
        #expect(WheelMotion.position(start: 10, translation: -100, rowHeight: 50, count: 120) == 12)
    }

    @Test func dragStretchesOnlyALittlePastTheEnds() {
        let pastStart = WheelMotion.position(start: 0, translation: 500, rowHeight: 50, count: 120)
        #expect(pastStart < 0)
        #expect(pastStart > -0.6)
        let pastEnd = WheelMotion.position(start: 119, translation: -500, rowHeight: 50, count: 120)
        #expect(pastEnd > 119)
        #expect(pastEnd < 119.6)
    }

    @Test func settlesOnTheNearestRowWithinRange() {
        #expect(WheelMotion.settle(start: 10, predictedTranslation: -130, rowHeight: 50, count: 120) == 13)
        #expect(WheelMotion.settle(start: 2, predictedTranslation: 5000, rowHeight: 50, count: 120) == 0)
        #expect(WheelMotion.settle(start: 1, predictedTranslation: -5000, rowHeight: 50, count: 3) == 2)
    }
}

struct NeckWidthTests {
    @Test func classicNeckAtTwentyFiveMinutes() {
        #expect(abs(HourglassProfile.neckHalfWidth(forMinutes: 25) - 0.05) < 1e-9)
    }

    @Test func longerSessionsNarrowTheNeck() {
        let widths = [1.0, 5, 15, 25, 45, 90, 120].map(HourglassProfile.neckHalfWidth(forMinutes:))
        #expect(zip(widths, widths.dropFirst()).allSatisfy { $0 > $1 })
    }

    @Test func neckStaysWithinSaneBounds() {
        #expect(HourglassProfile.neckHalfWidth(forMinutes: 0) <= 0.2)
        #expect(HourglassProfile.neckHalfWidth(forMinutes: 10_000) >= 0.018)
    }
}

struct EasedValueTests {
    private let start = Date(timeIntervalSinceReferenceDate: 0)

    @Test func glidesTowardsTheTargetWithoutOvershooting() {
        var value = EasedValue(0, timeConstant: 0.1)
        _ = value.advance(toward: 1, at: start)
        let step = value.advance(toward: 1, at: start.addingTimeInterval(0.1))
        #expect(step > 0.6)
        #expect(step < 0.65)
        let later = value.advance(toward: 1, at: start.addingTimeInterval(2))
        #expect(later <= 1)
        #expect(later > 0.999)
    }

    @Test func instantlyJumpsStraightThere() {
        var value = EasedValue(0)
        #expect(value.advance(toward: 5, at: start, instantly: true) == 5)
    }
}

struct PhaseSelectionTests {
    private let start = Date(timeIntervalSinceReferenceDate: 1_000_000)

    @Test func anIdleTimerCanSwitchPhase() {
        var timer = PomodoroTimer()
        timer.select(.longBreak)
        #expect(timer.phase == .longBreak)
        #expect(timer.remaining(at: start) == 15 * 60)
    }

    @Test func aRunningTimerKeepsItsPhase() {
        var timer = PomodoroTimer()
        timer.start(at: start)
        timer.select(.shortBreak)
        #expect(timer.phase == .focus)
    }

    @Test func aHandPickedLongBreakStartsAFreshRound() {
        var settings = PomodoroSettings()
        settings.sessionsBeforeLongBreak = 2
        var timer = PomodoroTimer(settings: settings)
        // One focus session done, so the next one would earn a long break.
        timer.start(at: start)
        timer.completeIfFinished(at: start.addingTimeInterval(25 * 60))
        timer.select(.longBreak)
        timer.start(at: start.addingTimeInterval(30 * 60))
        timer.completeIfFinished(at: start.addingTimeInterval(45 * 60))
        #expect(timer.phase == .focus)
        #expect(timer.nextPhase == .shortBreak)
    }

    @Test func minutesCanBeSetPerPhaseAndAreClamped() {
        var settings = PomodoroSettings()
        settings.setMinutes(40, for: .focus)
        settings.setMinutes(500, for: .longBreak)
        #expect(settings.minutes(for: .focus) == 40)
        #expect(settings.minutes(for: .longBreak) == PomodoroSettings.minuteRange.upperBound)
    }

    @Test func pickerOrderListsEveryPhaseOnce() {
        #expect(Set(SessionPhase.pickerOrder) == Set(SessionPhase.allCases))
        #expect(SessionPhase.focus.pickerIndex == 1)
    }
}

struct SpringValueTests {
    private let start = Date(timeIntervalSinceReferenceDate: 0)

    @Test func startsGentlyAndSettlesWithoutOvershooting() {
        var value = SpringValue(0, stiffness: 16)
        _ = value.advance(toward: 1, at: start)
        let firstFrame = value.advance(toward: 1, at: start.addingTimeInterval(1.0 / 60))
        // Eases in: the first frame moves far less than a plain exponential would.
        #expect(firstFrame > 0)
        #expect(firstFrame < 0.05)
        var peak = firstFrame
        for frame in 2...60 {
            peak = max(peak, value.advance(toward: 1, at: start.addingTimeInterval(Double(frame) / 60)))
        }
        #expect(peak <= 1 + 1e-9)
        #expect(value.value > 0.99)
    }

    @Test func aLongPauseDoesNotBlowUp() {
        var value = SpringValue(0)
        _ = value.advance(toward: 1, at: start)
        let after = value.advance(toward: 1, at: start.addingTimeInterval(30))
        #expect(after.isFinite)
        #expect(after <= 1 + 1e-9)
    }
}
