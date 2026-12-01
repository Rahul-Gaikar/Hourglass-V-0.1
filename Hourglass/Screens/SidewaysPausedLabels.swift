import SwiftUI

/// What's shown while the phone lies on its side and the session is paused, laid out for landscape.
/// The caller turns it to match the phone (the app itself stays in portrait).
struct SidewaysPausedLabels: View {
    /// Two layouts are being tried; switch here to compare them.
    enum Layout {
        /// Time in the top-left corner, hint in the top-right.
        case corners
        /// Time centred along the top, hint in the bottom-right.
        case centred
    }

    static let layout = Layout.centred

    let remaining: TimeInterval
    /// Only true when turning upright will actually resume (the session was paused by turning sideways).
    let showsResumeHint: Bool

    var body: some View {
        Group {
            switch Self.layout {
            case .corners:
                HStack(alignment: .top) {
                    time(alignment: .leading)
                    Spacer()
                    hint
                }
            case .centred:
                VStack {
                    time(alignment: .center)
                    Spacer()
                    HStack {
                        Spacer()
                        hint
                    }
                }
            }
        }
        .padding(.horizontal, 64)
        .padding(.vertical, 22)
        .shadow(color: .black.opacity(0.45), radius: 12)
    }

    private func time(alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            Text("PAUSED")
                .font(.caption.weight(.semibold))
                .tracking(2)
                .foregroundStyle(.white.opacity(0.6))
            Text(TimeLabel.text(for: remaining))
                .font(.system(size: 48, weight: .thin, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
            Text("remaining")
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.55))
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var hint: some View {
        if showsResumeHint {
            Label("Turn upright to resume", systemImage: "rectangle.portrait.rotate")
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.6))
        }
    }
}

#Preview {
    SidewaysPausedLabels(remaining: 1122, showsResumeHint: true)
        .frame(width: 874, height: 402)
        .background(.black)
        .preferredColorScheme(.dark)
}
