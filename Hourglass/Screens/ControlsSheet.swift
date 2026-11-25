import SwiftUI

/// The bottom sheet shown when the timer isn't running: start or resume, reset, history, and the durations.
struct ControlsSheet: View {
    let phase: SessionPhase
    let state: PomodoroTimer.State
    @Binding var settings: PomodoroSettings
    let appliesNextSession: Bool
    let onPrimary: () -> Void
    let onReset: () -> Void
    let onHistory: () -> Void

    @State private var resets = 0

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                controls
                DurationsEditor(settings: $settings, appliesNextSession: appliesNextSession)
            }
            .padding(.horizontal, 24)
            .padding(.top, 28)
            .padding(.bottom, 16)
        }
        .scrollBounceBehavior(.basedOnSize)
        .sensoryFeedback(.impact(weight: .medium), trigger: resets)
    }

    private var controls: some View {
        HStack(spacing: 28) {
            TodayHistoryButton(action: onHistory)
                .frame(width: 92, alignment: .trailing)

            Button(action: onPrimary) {
                Image(systemName: "play.fill")
                    .font(.title)
                    .frame(width: 72, height: 72)
            }
            .buttonStyle(.glassProminent)
            .buttonBorderShape(.circle)
            .tint(LiquidPalette.forPhase(phase).depth)
            .accessibilityLabel(state == .idle ? "Start" : "Resume")

            Button {
                resets += 1
                onReset()
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(.title2)
                    .frame(width: 56, height: 56)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .disabled(state == .idle)
            .accessibilityLabel("Reset")
            .frame(width: 92, alignment: .leading)
        }
    }
}

#Preview {
    @Previewable @State var settings = PomodoroSettings()
    Color.black
        .sheet(isPresented: .constant(true)) {
            ControlsSheet(
                phase: .focus,
                state: .paused(remaining: 600),
                settings: $settings,
                appliesNextSession: true,
                onPrimary: {},
                onReset: {},
                onHistory: {}
            )
            .presentationDetents([.medium, .large])
        }
        .modelContainer(for: FocusSession.self, inMemory: true)
        .preferredColorScheme(.dark)
}
