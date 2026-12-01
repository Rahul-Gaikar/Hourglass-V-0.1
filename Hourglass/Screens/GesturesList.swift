import SwiftUI

/// Every gesture in one place, at the bottom of the durations sheet, for anyone who missed a hint.
struct GesturesList: View {
    /// Debug builds only: shows the welcome card and every hint again, for testing.
    var onResetOnboarding: (() -> Void)?

    private static let gestures: [(systemImage: String, title: String, detail: String)] = [
        ("arrow.trianglehead.2.clockwise.rotate.90", "Turn the phone over", "Starts the next session."),
        ("hand.draw", "Hold the glass and spin it", "Starts a session without turning the phone."),
        ("hand.tap", "Tap during a session", "Shows the time for a moment."),
        ("chevron.compact.up", "Pull up from the bottom", "Controls during a session, the plan between them."),
        ("arrow.left.and.right", "Swipe sideways between sessions", "Change the length or the mode."),
        ("iphone.landscape", "Lay the phone on its side", "Pauses; stand it up to carry on."),
        ("iphone.radiowaves.left.and.right", "Shake", "Asks whether to reset the session."),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("GESTURES")
                .font(.caption2.weight(.semibold))
                .tracking(1.5)
                .foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
            ForEach(Self.gestures, id: \.title) { gesture in
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: gesture.systemImage)
                        .font(.body)
                        .frame(width: 26)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(gesture.title)
                            .font(.subheadline.weight(.medium))
                        Text(gesture.detail)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            #if DEBUG
                if let onResetOnboarding {
                    Button(
                        "Reset onboarding (debug only)", systemImage: "arrow.counterclockwise",
                        action: onResetOnboarding
                    )
                    .font(.footnote)
                    .padding(.top, 8)
                }
            #endif
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview {
    GesturesList()
        .padding()
        .preferredColorScheme(.dark)
}
