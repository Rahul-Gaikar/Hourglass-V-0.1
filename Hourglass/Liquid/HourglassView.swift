import SwiftUI

/// The hourglass: liquid drawn in a `Canvas` inside a thin, clean glass outline.
///
/// Meant to fill the whole display: the bulbs' far ends run edge to edge, and the corners are
/// clipped concentric with the container (the display, when full screen) so the glass meets the
/// screen's own rounded corners.
struct HourglassView: View {
    private static let minimumCornerRadius: CGFloat = 34

    let progress: Double
    let isFlowing: Bool
    let palette: LiquidPalette
    let frame: LiquidFrame
    /// Drawn upside down, because the phone was physically turned over to start.
    var isTurnedOver = false
    /// Extra turn while being spun by hand, in radians (clockwise).
    var spin: Double = 0
    var profile: HourglassProfile = .standard
    /// Points the glass is drawn in from every edge (the ready-to-spin cue). Its corners stay
    /// concentric with the screen's, so it reads as a smaller copy of the display.
    var inset: CGFloat = 0

    var body: some View {
        let scene = LiquidScene(
            progress: progress,
            isFlowing: isFlowing,
            palette: palette,
            frame: frame,
            profile: profile,
            spin: spin
        )
        GeometryReader { proxy in
            let size = proxy.size
            // Shrink while turned sideways so the whole glass stays on screen mid-spin.
            let sidewaysFit = size.height > 0 ? min(1, size.width / size.height) : 1
            let scale = 1 - (1 - sidewaysFit) * abs(sin(spin))
            vessel(scene)
                .padding(inset)
                .rotationEffect(.radians((isTurnedOver ? .pi : 0) + spin))
                .scaleEffect(scale)
        }
        // The time label carries the same information for VoiceOver.
        .accessibilityHidden(true)
    }

    private func vessel(_ scene: LiquidScene) -> some View {
        let shape = HourglassShape(profile: profile)
        return ZStack {
            // A faint sheen, as if light catches the glass from the left.
            shape.fill(
                LinearGradient(
                    colors: [.white.opacity(0.08), .white.opacity(0.015), .white.opacity(0.04)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            Canvas { context, size in
                scene.draw(in: &context, size: size)
            }
            shape.stroke(
                LinearGradient(
                    colors: [.white.opacity(0.55), .white.opacity(0.15), .white.opacity(0.35)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 1
            )
        }
        // Concentric with the display's corners; the minimum keeps them rounded when the glass is
        // drawn in or turned, where there's no screen corner to follow.
        .clipShape(
            ConcentricRectangle(corners: .concentric(minimum: .fixed(Self.minimumCornerRadius)), isUniform: true))
    }
}

#Preview("Half drained, tilted") {
    HourglassView(
        progress: 0.4,
        isFlowing: true,
        palette: .forPhase(.focus),
        frame: LiquidFrame(angle: -0.25, waveAmplitude: 0.3, wavePhase: 1)
    )
    .ignoresSafeArea()
    .background(.black)
}

#Preview("Mid-spin") {
    HourglassView(
        progress: 1,
        isFlowing: false,
        palette: .forPhase(.focus),
        frame: .still,
        spin: 2.2
    )
    .ignoresSafeArea()
    .background(.black)
}
