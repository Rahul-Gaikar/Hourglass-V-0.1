import SwiftUI

/// Edits the pomodoro durations: wheels for the minutes (the system ticks a haptic per step) and a
/// stepper for how often a long break comes round. Shown in the durations sheet.
struct DurationsEditor: View {
    @Binding var settings: PomodoroSettings
    /// Shown as a note when edits will wait for the current session to end.
    let appliesNextSession: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Durations")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            // Side-by-side wheels, like the Clock app's timer.
            HStack(spacing: 0) {
                minutesWheel("Focus", value: $settings.focusMinutes)
                minutesWheel("Short break", value: $settings.shortBreakMinutes)
                minutesWheel("Long break", value: $settings.longBreakMinutes)
            }

            Stepper(
                value: $settings.sessionsBeforeLongBreak,
                in: PomodoroSettings.sessionsBeforeLongBreakRange
            ) {
                LabeledContent("Long break every") {
                    Text(Self.sessionsText(settings.sessionsBeforeLongBreak))
                        .monospacedDigit()
                }
            }
            .sensoryFeedback(.selection, trigger: settings.sessionsBeforeLongBreak)

            HStack {
                Button("Reset to defaults") {
                    settings = PomodoroSettings()
                }
                .font(.footnote)
                .disabled(settings == PomodoroSettings())
                Spacer()
                if appliesNextSession {
                    Text("Applies from the next session")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func minutesWheel(_ title: String, value: Binding<Int>) -> some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
            Picker(title, selection: value) {
                ForEach(PomodoroSettings.minuteRange, id: \.self) { minutes in
                    Text("\(minutes) min")
                        .monospacedDigit()
                }
            }
            .pickerStyle(.wheel)
            .frame(maxWidth: .infinity)
            .frame(height: 150)
            // Keep each wheel's touch area to its own column so neighbours don't steal drags.
            .clipped()
            .contentShape(.rect)
        }
        .frame(maxWidth: .infinity)
    }

    static func sessionsText(_ count: Int) -> String {
        count == 1 ? "1 focus session" : "\(count) focus sessions"
    }
}

#Preview {
    @Previewable @State var settings = PomodoroSettings()
    DurationsEditor(settings: $settings, appliesNextSession: true)
        .padding()
        .preferredColorScheme(.dark)
}
