import SwiftUI

/// What forms under a finger held on the glass: a small Liquid Glass lens whose rim fills clockwise as
/// the hold builds. When the rim closes the lens swells slightly and fades as the glass draws in,
/// ready to be spun.
struct HoldRing: View {
    /// 0...1 of the rim filled.
    let progress: Double
    let opacity: Double
    /// Grows in under the finger and out as the glass draws in (`ScreenTouch.ringScale`).
    var scale: Double = 1
    /// The glow round the rim: the colour of the session the hold will start. The rim itself is
    /// white, so it shows over both the dark glass and the liquid.
    let colour: Color

    static let diameter: CGFloat = 116
    private static let lineWidth: CGFloat = 3

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            // Clear rather than regular glass: regular is tinted dark in this dark-mode app, which read as
            // a dark disc over the liquid. Clear lets the liquid show through, bent by the lens.
            Color.clear
                .glassEffect(.clear, in: .circle)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(.white, style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                // Sits on the lens's edge.
                .padding(Self.lineWidth / 2)
                .shadow(color: colour, radius: 6)
        }
        .frame(width: Self.diameter, height: Self.diameter)
        // With Reduce Motion it only fades.
        .scaleEffect(reduceMotion ? 1 : scale)
        .opacity(opacity)
    }
}

#Preview {
    ZStack {
        LinearGradient(colors: [.orange, .red], startPoint: .top, endPoint: .bottom)
        HoldRing(progress: 0.65, opacity: 1, colour: LiquidPalette.forPhase(.focus).surface)
    }
    .ignoresSafeArea()
}
