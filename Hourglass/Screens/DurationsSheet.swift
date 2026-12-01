import SwiftUI

/// The durations, opened from the plan card, with every gesture listed underneath.
struct DurationsSheet: View {
    @Binding var settings: PomodoroSettings
    let appliesNextSession: Bool
    /// Debug builds only: passed through to the gestures list.
    var onResetOnboarding: (() -> Void)?

    var body: some View {
        ScrollView {
            VStack(spacing: 36) {
                DurationsEditor(settings: $settings, appliesNextSession: appliesNextSession)
                GesturesList(onResetOnboarding: onResetOnboarding)
            }
            .padding(.horizontal, 24)
            .padding(.top, 28)
            .padding(.bottom, 16)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

#Preview {
    @Previewable @State var settings = PomodoroSettings()
    Color.black
        .sheet(isPresented: .constant(true)) {
            DurationsSheet(settings: $settings, appliesNextSession: false)
                .presentationDetents([.medium, .large])
        }
        .preferredColorScheme(.dark)
}
