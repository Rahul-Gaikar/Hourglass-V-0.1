import Foundation
import Testing

@testable import Hourglass

struct SessionPlanTests {
    private let settings = PomodoroSettings()  // 25 / 5 / 15, long break every 4.
    private let now = Date(timeIntervalSinceReferenceDate: 0)

    @Test func fitsAsManyFocusSessionsAsTheTimeAllows() {
        // F25 B5 F25 = 55 min; another break and focus would be 85.
        #expect(SessionPlan.focusSessions(fitting: 60, settings: settings) == 2)
        #expect(SessionPlan.focusSessions(fitting: 90, settings: settings) == 3)
        // Four focus sessions and three short breaks: 115 min.
        #expect(SessionPlan.focusSessions(fitting: 120, settings: settings) == 4)
        // The fourth break is the long one: 115 + 15 + 25 = 155.
        #expect(SessionPlan.focusSessions(fitting: 180, settings: settings) == 5)
    }

    @Test func alwaysPlansAtLeastOneSession() {
        var long = settings
        long.focusMinutes = 90
        #expect(SessionPlan.focusSessions(fitting: 60, settings: long) == 1)
    }

    @Test func stepsAlternateAndEndOnFocus() {
        var short = settings
        short.sessionsBeforeLongBreak = 2
        #expect(
            SessionPlan.steps(focusSessions: 3, settings: short) == [
                .focus, .shortBreak, .focus, .longBreak, .focus,
            ])
    }

    @Test func tracksTheCurrentStepFromFocusDone() {
        var plan = SessionPlan(targetMinutes: 120, settings: settings)
        #expect(plan.currentStep(phase: .focus) == 0)
        plan.recordFocus()
        #expect(plan.currentStep(phase: .shortBreak) == 1)
        #expect(plan.currentStep(phase: .focus) == 2)
        for _ in 0..<5 { plan.recordFocus() }
        #expect(plan.isComplete)
        #expect(plan.focusDone == 4)
    }

    @Test func finishesWhenTheRemainingSessionsWouldEnd() {
        let plan = SessionPlan(targetMinutes: 120, settings: settings)
        let timer = PomodoroTimer(settings: settings)
        #expect(plan.finishDate(timer: timer, settings: settings, at: now) == now.addingTimeInterval(115 * 60))
    }

    @Test func describesWhereThePlanIs() {
        var plan = SessionPlan(targetMinutes: 120, settings: settings)
        #expect(plan.progressLine(phase: .focus) == "Focus · 1 of 4")
        plan.recordFocus()
        #expect(plan.progressLine(phase: .shortBreak) == "Short break · 1 of 4 done")
        for _ in 0..<3 { plan.recordFocus() }
        #expect(plan.progressLine(phase: .longBreak) == "All 4 done")
    }

    @Test func labelsTheLengths() {
        #expect(SessionPlan.label(minutes: 120) == "2 h")
        #expect(SessionPlan.label(minutes: 90) == "1.5 h")
    }
}

@MainActor
struct PlanModelTests {
    private let now = Date(timeIntervalSinceReferenceDate: 0)

    private func makeModel(defaults: UserDefaults? = nil) -> TimerModel {
        let defaults = defaults ?? freshDefaults()
        return TimerModel(defaults: defaults, notifier: FakeNotifier(), liveActivity: FakeLiveActivity())
    }

    private func freshDefaults() -> UserDefaults {
        let name = "PlanModelTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func aPlanStartsAFreshRoundWithFocus() {
        let model = makeModel()
        model.selectPhase(.longBreak)
        model.startPlan(minutes: 60, at: now)
        #expect(model.timer.phase == .focus)
        #expect(model.timer.state == .idle)
        #expect(model.plan?.focusSessions == 2)
    }

    @Test func completedFocusSessionsCountButSkippedOnesDoNot() {
        let model = makeModel()
        model.startPlan(minutes: 60, at: now)
        model.flip(at: now)
        model.refresh(at: now.addingTimeInterval(25 * 60))
        #expect(model.plan?.focusDone == 1)
        model.flip(at: now.addingTimeInterval(26 * 60))
        model.skip(at: now.addingTimeInterval(27 * 60))  // The break.
        model.flip(at: now.addingTimeInterval(28 * 60))
        model.skip(at: now.addingTimeInterval(29 * 60))  // Focus, skipped.
        #expect(model.plan?.focusDone == 1)
    }

    @Test func aFinishedPlanIsKeptUntilTheNextSessionStarts() {
        let model = makeModel()
        model.startPlan(minutes: 25, at: now)
        model.flip(at: now)
        model.refresh(at: now.addingTimeInterval(25 * 60))
        #expect(model.plan?.isComplete == true)
        model.flip(at: now.addingTimeInterval(30 * 60))
        #expect(model.plan == nil)
    }

    @Test func changingDurationsRefitsThePlanButKeepsWhatsDone() {
        let model = makeModel()
        var quick = PomodoroSettings()
        quick.focusMinutes = 50
        quick.shortBreakMinutes = 10
        model.startPlan(minutes: 120, at: now)
        #expect(model.plan?.focusSessions == 4)
        model.updateSettings(quick)
        // F50 B10 F50 = 110 min.
        #expect(model.plan?.focusSessions == 2)
        #expect(model.plan?.focusDone == 0)
    }

    @Test func thePlanSurvivesARelaunch() {
        let defaults = freshDefaults()
        let model = makeModel(defaults: defaults)
        model.startPlan(minutes: 120, at: now)
        let relaunched = makeModel(defaults: defaults)
        #expect(relaunched.plan == model.plan)
        relaunched.endPlan()
        #expect(makeModel(defaults: defaults).plan == nil)
    }
}
