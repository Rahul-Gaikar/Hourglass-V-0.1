import SwiftUI

/// Takes the dock's place to ask before focus time is thrown away. Drawn inside the overlay (not as a
/// system dialog) so it turns with a flipped hourglass and reads the right way up.
struct ConfirmationCard: View {
    let confirmation: ControlConfirmation
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 6) {
                Text(confirmation.title)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .accessibilityAddTraits(.isHeader)
                Text(confirmation.message)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.7))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.center)

            HStack(spacing: 10) {
                Button(action: onCancel) {
                    Text("Cancel")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.glass)

                Button(role: .destructive, action: onConfirm) {
                    Text(confirmation.confirmTitle)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.glassProminent)
                .tint(Color(red: 0.92, green: 0.3, blue: 0.24))
            }
            .font(.headline)
            .buttonBorderShape(.capsule)
        }
        .padding(18)
        .glassEffect(.regular, in: .rect(cornerRadius: 32))
        .sensoryFeedback(.warning, trigger: confirmation)
    }
}

#Preview {
    var timer = PomodoroTimer()
    timer.start(at: .now.addingTimeInterval(-12 * 60))
    return ZStack(alignment: .bottom) {
        LinearGradient(colors: [.black, .orange], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
        if let confirmation = ControlConfirmation.reset(timer, at: .now) {
            ConfirmationCard(confirmation: confirmation, onConfirm: {}, onCancel: {})
                .padding()
        }
    }
    .preferredColorScheme(.dark)
}
