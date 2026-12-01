import SwiftUI

/// One row of a `PickerWheel`.
struct WheelRow: Equatable, Sendable {
    let title: String
    /// Shown under the title, only while the row is centred.
    var subtitle: String?
}

/// A vertical wheel of large labels drawn around a fractional `position`: the centred row is big and
/// bright on a glass plate, its neighbours shrink and fade. Animatable, so a snap between rows
/// glides through every row in between instead of cross-fading.
@Animatable
struct PickerWheel: View {
    var position: Double
    @AnimatableIgnored let rows: [WheelRow]
    @AnimatableIgnored let rowHeight: CGFloat
    @AnimatableIgnored let fontSize: CGFloat
    @AnimatableIgnored let plateWidth: CGFloat
    @AnimatableIgnored let accent: Color
    @AnimatableIgnored let onSelect: (Int) -> Void

    /// How many rows above and below the centre are drawn.
    private static let reach = 3

    var body: some View {
        let centre = Int(position.rounded()).clamped(to: 0...max(0, rows.count - 1))
        let visible = max(0, centre - Self.reach)...min(rows.count - 1, centre + Self.reach)
        ZStack {
            Color.clear
                .frame(width: plateWidth, height: rowHeight * 1.25)
                .glassEffect(.regular, in: .rect(cornerRadius: rowHeight * 0.32))

            ForEach(visible, id: \.self) { index in
                let distance = Double(index) - position
                label(rows[index], closeness: max(0, 1 - abs(distance)))
                    // Hit area set before the offset so it moves with the row.
                    .frame(width: plateWidth, height: rowHeight)
                    .contentShape(.rect)
                    .onTapGesture { onSelect(index) }
                    .scaleEffect(Self.scale(at: abs(distance)))
                    .opacity(Self.opacity(at: abs(distance)))
                    .offset(y: Self.offset(at: distance) * rowHeight)
            }
        }
        .frame(height: rowHeight * 6)
    }

    private func label(_ row: WheelRow, closeness: Double) -> some View {
        VStack(spacing: 2) {
            Text(row.title)
                .font(.system(size: fontSize, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
            if let subtitle = row.subtitle {
                Text(subtitle)
                    .font(.system(size: fontSize * 0.36, weight: .semibold, design: .rounded))
                    .foregroundStyle(accent)
                    .opacity(closeness)
                    // Takes no room unless centred, so neighbours line up on their titles.
                    .frame(height: fontSize * 0.45 * closeness, alignment: .top)
                    .clipped()
            }
        }
        .fixedSize()
    }

    /// Rows bunch together slightly away from the centre, like a drum seen edge-on.
    private static func offset(at distance: Double) -> CGFloat {
        let magnitude = abs(distance)
        let bunched = magnitude <= 1 ? magnitude : 1 + (magnitude - 1) * 0.78
        return CGFloat(distance < 0 ? -bunched : bunched)
    }

    private static func scale(at distance: Double) -> CGFloat {
        // Split up: as one expression inside `CGFloat(...)` the type checker gave up on it.
        let nearShrink: Double = 0.42 * min(distance, 1)
        let farShrink: Double = 0.1 * max(0, min(distance, 3) - 1)
        return CGFloat(1 - nearShrink - farShrink)
    }

    private static func opacity(at distance: Double) -> Double {
        if distance <= 1 { return 1 - 0.45 * distance }
        return max(0, 0.55 - 0.22 * (distance - 1))
    }
}

#Preview {
    PickerWheel(
        position: 24.3,
        rows: (1...120).map { WheelRow(title: "\($0):00") },
        rowHeight: 52,
        fontSize: 40,
        plateWidth: 168,
        accent: .orange,
        onSelect: { _ in }
    )
    .background(.black)
}
