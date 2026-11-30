import SwiftData
import SwiftUI

/// The glass card pulled up from the bottom while a session is running or paused: restart, pause or
/// resume, skip, and how today is going.
struct SessionControls: View {
    let timer: PomodoroTimer
    let plan: SessionPlan?
    let settings: PomodoroSettings
    /// A gesture to teach, until it's been tried.
    var tip: String?
    let onRestart: () -> Void
    let onPauseResume: () -> Void
    let onSkip: () -> Void
    let onHistory: () -> Void

    private var isRunning: Bool {
        timer.isRunning
    }

    var body: some View {
        VStack(spacing: 18) {
            Capsule()
                .fill(.white.opacity(0.3))
                .frame(width: 36, height: 5)
                .accessibilityHidden(true)

            HStack(alignment: .top, spacing: 0) {
                SmallControl(title: "Restart", systemImage: "arrow.counterclockwise", action: onRestart)
                primaryControl
                SmallControl(title: skipTitle, systemImage: "forward.end.fill", action: onSkip)
            }

            TodayRow(timer: timer, plan: plan, settings: settings, onHistory: onHistory)

            if let tip {
                Label(tip, systemImage: "iphone.landscape")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.55))
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 22)
        .frame(maxWidth: .infinity)
        .glassEffect(.regular, in: ConcentricRectangle(corners: .concentric(minimum: .fixed(28)), isUniform: true))
    }

    private var skipTitle: String {
        timer.nextPhase == .focus ? "Skip to focus" : "Skip to break"
    }

    private var primaryControl: some View {
        VStack(spacing: 8) {
            Button(action: onPauseResume) {
                Image(systemName: isRunning ? "pause.fill" : "play.fill")
                    .font(.title)
                    .foregroundStyle(.black)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 72, height: 72)
            }
            .buttonStyle(.glassProminent)
            .buttonBorderShape(.circle)
            .tint(.white)
            Text(isRunning ? "Pause" : "Resume")
                .font(.caption.weight(.medium))
                .foregroundStyle(.white.opacity(0.85))
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// A round glass button with a caption underneath.
private struct SmallControl: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    var body: some View {
        // The extra spacing puts the caption on the same line as the big button's.
        VStack(spacing: 20) {
            Button(action: action) {
                Image(systemName: systemImage)
                    .font(.title3)
                    .frame(width: 48, height: 48)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.white.opacity(0.7))
        }
        // Lines the small buttons up with the middle of the big one.
        .padding(.top, 12)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    ZStack(alignment: .bottom) {
        Color.black.ignoresSafeArea()
        SessionControls(
            timer: PomodoroTimer(),
            plan: nil,
            settings: PomodoroSettings(),
            onRestart: {},
            onPauseResume: {},
            onSkip: {},
            onHistory: {}
        )
        .padding(10)
    }
    .ignoresSafeArea(edges: .bottom)
    .modelContainer(for: FocusSession.self, inMemory: true)
    .preferredColorScheme(.dark)
}
