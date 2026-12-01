import SwiftUI

/// A plan's sessions as one bar of segments, each as long as its session and in its liquid's colour.
/// Done sessions are solid, the current one is outlined, and the rest are faint.
struct PlanBar: View {
    let plan: SessionPlan
    let settings: PomodoroSettings
    let phase: SessionPhase
    var height: CGFloat = 8

    var body: some View {
        let steps = plan.steps(settings: settings)
        let current = plan.currentStep(phase: phase)
        GeometryReader { proxy in
            // Long plans of short sessions still fit: thinner gaps, and no minimum segment width.
            let gap: CGFloat = steps.count > 24 ? 1 : 3
            let total = CGFloat(max(1, SessionPlan.totalMinutes(of: steps, settings: settings)))
            let width = max(0, proxy.size.width - gap * CGFloat(max(0, steps.count - 1)))
            HStack(spacing: gap) {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    let isDone = plan.isComplete || index < current
                    let isCurrent = !plan.isComplete && index == current
                    Capsule()
                        .fill(LiquidPalette.forPhase(step).surface.opacity(isDone ? 1 : isCurrent ? 0.55 : 0.22))
                        .overlay {
                            if isCurrent {
                                Capsule().strokeBorder(.white.opacity(0.8), lineWidth: 1)
                            }
                        }
                        .frame(width: width * CGFloat(settings.minutes(for: step)) / total)
                }
            }
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityLabel(plan.progressLine(phase: phase))
    }
}

#Preview {
    var plan = SessionPlan(targetMinutes: 120, settings: PomodoroSettings())
    plan.recordFocus()
    return PlanBar(plan: plan, settings: PomodoroSettings(), phase: .shortBreak)
        .padding()
        .background(.black)
}
