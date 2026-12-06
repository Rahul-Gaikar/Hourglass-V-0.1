import SwiftUI

/// A one-line glass hint over the glass, teaching a gesture the moment it becomes useful.
struct HintCapsule: View {
    let hint: OnboardingProgress.Hint

    var body: some View {
        Label(hint.text, systemImage: hint.systemImage)
            .font(.footnote.weight(.medium))
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .glassEffect(.regular, in: .capsule)
            .padding(.horizontal, 24)
    }
}

#Preview {
    HintCapsule(hint: .tapOrSwipeUp)
        .padding()
        .background(.black)
        .preferredColorScheme(.dark)
}
