import SwiftUI

/// The glass card pulled up from the bottom between sessions: plan a block of focus time, see how
/// today is going, change the durations, or start without turning the phone over.
struct PlanCard: View {
    let timer: PomodoroTimer
    let plan: SessionPlan?
    let settings: PomodoroSettings
    let onPickPlan: (_ minutes: Int?) -> Void
    let onDurations: () -> Void
    let onStart: () -> Void
    let onHistory: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Capsule()
                .fill(.white.opacity(0.3))
                .frame(width: 36, height: 5)
                .accessibilityHidden(true)

            planSection

            TodayRow(timer: timer, plan: activePlan, settings: settings, onHistory: onHistory)

            HStack(spacing: 12) {
                Button(action: onDurations) {
                    Label("Durations", systemImage: "slider.horizontal.3")
                        .frame(maxWidth: .infinity, minHeight: 32)
                }
                .buttonStyle(.glass)

                Button(action: onStart) {
                    Label("Start", systemImage: "play.fill")
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity, minHeight: 32)
                }
                .buttonStyle(.glassProminent)
                .tint(.white)
                .accessibilityLabel("Start \(timer.phase.title.lowercased())")
            }
            .font(.subheadline.weight(.semibold))
            .buttonBorderShape(.capsule)
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 22)
        .frame(maxWidth: .infinity)
        .glassEffect(.regular, in: ConcentricRectangle(corners: .concentric(minimum: .fixed(28)), isUniform: true))
    }

    /// The plan still being worked through; a finished one shows as finished in the section only.
    private var activePlan: SessionPlan? {
        plan?.isComplete == false ? plan : nil
    }

    private var planSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("PLAN")
                .font(.caption2.weight(.semibold))
                .tracking(1.5)
                .foregroundStyle(.white.opacity(0.5))
                .accessibilityAddTraits(.isHeader)

            HStack(spacing: 6) {
                choice("Free", isSelected: activePlan == nil) { onPickPlan(nil) }
                ForEach(SessionPlan.choices, id: \.self) { minutes in
                    choice(SessionPlan.label(minutes: minutes), isSelected: activePlan?.targetMinutes == minutes) {
                        onPickPlan(minutes)
                    }
                }
            }

            summary
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.65))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var summary: some View {
        if let plan, plan.isComplete {
            Label("Plan complete: \(plan.focusSessions) focus sessions done", systemImage: "checkmark.circle.fill")
        } else if let plan = activePlan {
            let steps = plan.steps(settings: settings)
            let breaks = steps.filter(\.isBreak).count
            Text(
                "\(plan.focusSessions) focus · \(breaks) \(breaks == 1 ? "break" : "breaks") · "
                    + "\(SessionPlan.totalMinutes(of: steps, settings: settings)) min. "
                    + "Turn the hourglass over to start each one."
            )
        } else {
            Text("No end time. Turn the hourglass over whenever you're ready.")
        }
    }

    private func choice(_ title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: 34)
                .foregroundStyle(isSelected ? .black : .white)
                .background(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.white.opacity(0.1)), in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: isSelected) { _, selected in selected }
    }
}

#Preview {
    var plan = SessionPlan(targetMinutes: 120, settings: PomodoroSettings())
    plan.recordFocus()
    return ZStack(alignment: .bottom) {
        Color.black.ignoresSafeArea()
        PlanCard(
            timer: PomodoroTimer(),
            plan: plan,
            settings: PomodoroSettings(),
            onPickPlan: { _ in },
            onDurations: {},
            onStart: {},
            onHistory: {}
        )
        .padding(8)
    }
    .modelContainer(for: FocusSession.self, inMemory: true)
    .preferredColorScheme(.dark)
}
