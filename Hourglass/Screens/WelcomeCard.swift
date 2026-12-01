import SwiftUI

/// Shown once, on the first launch: the one gesture that matters (turning the phone over) and why
/// the app asks to send alerts. Continuing asks for that permission while the phone is still upright,
/// rather than on the first flip, when the system's prompt would appear upside down.
struct WelcomeCard: View {
    let onContinue: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Text("Hourglass")
                .font(.largeTitle.weight(.semibold))
                .foregroundStyle(.white)
                .accessibilityAddTraits(.isHeader)

            row(
                "arrow.trianglehead.2.clockwise.rotate.90",
                "Turn your phone over to start a focus session. When it ends, turn it again for the break."
            )
            row("bell", "Hourglass rings when a session ends, even when the app is closed.")
            row("hand.tap", "Everything else is a tap or a swipe away. Hints will show you as you go.")

            Button(action: onContinue) {
                Text("Continue")
                    .font(.headline)
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.glassProminent)
            .buttonBorderShape(.capsule)
            .tint(.white)
            .padding(.top, 4)
        }
        .padding(28)
        .frame(maxWidth: 420)
        .glassEffect(.regular, in: .rect(cornerRadius: 34))
        .padding(.horizontal, 16)
    }

    private func row(_ systemImage: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(.white)
                .frame(width: 28)
                .accessibilityHidden(true)
            Text(text)
                .font(.body)
                .foregroundStyle(.white.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        WelcomeCard(onContinue: {})
    }
    .preferredColorScheme(.dark)
}
