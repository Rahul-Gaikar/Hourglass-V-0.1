import SwiftData
import SwiftUI

/// The line above the dock that says where you are: today's focus, the plan's progress, or that the
/// session is paused. It always opens the history.
struct StatusChip: View {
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
            HStack(spacing: 10) {
                if case .paused = timer.state {
                    Image(systemName: "pause.fill")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.7))
                } else {
                    dots
                }
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    Text(line(at: context.date))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.45))
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .glassEffect(.regular, in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Shows your session history")
    }

    private var activePlan: SessionPlan? {
        plan?.isComplete == false ? plan : nil
    }

    private var focusMinutes: Int {
        Int((today.reduce(0) { $0 + $1.duration } / 60).rounded())
    }

    private func line(at now: Date) -> String {
        if case .paused = timer.state {
            return focusMinutes == 0 ? "Paused" : "Paused · today \(HistorySummary.duration(minutes: focusMinutes))"
        }
        if let plan = activePlan {
            let progress = plan.progressLine(phase: timer.phase)
            let finish = plan.finishDate(timer: timer, settings: settings, at: now)
            return "\(progress) · done by \(finish.formatted(date: .omitted, time: .shortened))"
        }
        return HistorySummary.chipLine(sessionCount: today.count, focusMinutes: focusMinutes)
    }

    /// Progress toward the long break.
    private var dots: some View {
        let length = timer.settings.effectiveSessionsBeforeLongBreak
        let done = timer.completedFocusSessions
        return HStack(spacing: 4) {
            ForEach(0..<length, id: \.self) { index in
                Circle()
                    .fill(
                        index < done
                            ? AnyShapeStyle(LiquidPalette.forPhase(timer.phase).surface)
                            : AnyShapeStyle(.white.opacity(0.25))
                    )
                    .frame(width: 6, height: 6)
            }
        }
        .accessibilityLabel("\(done) of \(length) sessions before a long break")
    }
}
