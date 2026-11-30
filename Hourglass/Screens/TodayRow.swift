import SwiftData
import SwiftUI

/// How today is going, at the bottom of both glass cards; a tap opens the history.
///
/// With a plan under way it shows the plan's progress and when it would end; otherwise today's
/// focus total and progress toward the long break.
struct TodayRow: View {
    let timer: PomodoroTimer
    let plan: SessionPlan?
    let settings: PomodoroSettings
    let onHistory: () -> Void
    @Query private var today: [FocusSession]

    init(
        timer: PomodoroTimer,
        plan: SessionPlan?,
        settings: PomodoroSettings,
        now: Date = .now,
        onHistory: @escaping () -> Void
    ) {
        self.timer = timer
        self.plan = plan
        self.settings = settings
        self.onHistory = onHistory
        let startOfDay = Calendar.current.startOfDay(for: now)
        _today = Query(filter: #Predicate<FocusSession> { $0.endedAt >= startOfDay })
    }

    var body: some View {
        Button(action: onHistory) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    content
                }
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.4))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.white.opacity(0.07), in: .rect(cornerRadius: 18))
            .contentShape(.rect(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Shows your session history")
    }

    @ViewBuilder
    private var content: some View {
        if let plan {
            caption("PLAN · \(SessionPlan.label(minutes: plan.targetMinutes).uppercased())")
            TimelineView(.periodic(from: .now, by: 30)) { context in
                Text(planLine(plan, at: context.date))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)
            }
            PlanBar(plan: plan, settings: settings, phase: timer.phase, height: 6)
        } else {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    caption("TODAY")
                    Text(HistorySummary.todayLine(sessionCount: today.count, focusMinutes: focusMinutes))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white)
                }
                Spacer(minLength: 12)
                roundDots
            }
        }
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .tracking(1.5)
            .foregroundStyle(.white.opacity(0.5))
    }

    private func planLine(_ plan: SessionPlan, at now: Date) -> String {
        let progress = plan.progressLine(phase: timer.phase)
        guard !plan.isComplete else { return progress }
        let finish = plan.finishDate(timer: timer, settings: settings, at: now)
        return "\(progress) · done by \(finish.formatted(date: .omitted, time: .shortened))"
    }

    private var focusMinutes: Int {
        Int((today.reduce(0) { $0 + $1.duration } / 60).rounded())
    }

    private var roundDots: some View {
        let length = timer.settings.effectiveSessionsBeforeLongBreak
        let done = timer.completedFocusSessions
        return HStack(spacing: 5) {
            ForEach(0..<length, id: \.self) { index in
                Circle()
                    .fill(
                        index < done
                            ? AnyShapeStyle(LiquidPalette.forPhase(timer.phase).surface)
                            : AnyShapeStyle(.white.opacity(0.22))
                    )
                    .frame(width: 7, height: 7)
            }
        }
        .accessibilityLabel("\(done) of \(length) sessions before a long break")
    }
}
