import SwiftUI

/// The row of controls brought up from the bottom: the main action, with a control either side (or
/// one, to its left). Every button keeps its word underneath, so what each does is never a guess,
/// and a control keeps its place from one state to the next.
struct ControlsDock: View {
    struct Item {
        let title: String
        let systemImage: String
        let action: () -> Void
    }

    let leading: Item
    let primary: Item
    var trailing: Item?

    var body: some View {
        HStack(spacing: 0) {
            side(leading)
                // Alone beside the main button it keeps a fixed width, so a long label can't squeeze it.
                .frame(width: trailing == nil ? 84 : nil)
            Button(action: primary.action) {
                Label(primary.title, systemImage: primary.systemImage)
                    .font(.headline)
                    .foregroundStyle(.black)
                    .lineLimit(1)
                    .padding(.horizontal, 22)
                    .frame(minHeight: 56)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.glassProminent)
            .buttonBorderShape(.capsule)
            .tint(.white)
            .fixedSize()
            .frame(maxWidth: trailing == nil ? .infinity : nil)
            .layoutPriority(1)
            if let trailing {
                side(trailing)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 10)
        .glassEffect(.regular, in: .capsule)
    }

    private func side(_ item: Item) -> some View {
        Button(action: item.action) {
            VStack(spacing: 4) {
                Image(systemName: item.systemImage)
                    .font(.title3)
                    .frame(height: 24)
                Text(item.title)
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(.white.opacity(0.85))
            .frame(maxWidth: .infinity, minHeight: 56)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    ZStack(alignment: .bottom) {
        LinearGradient(colors: [.black, .orange], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
        VStack(spacing: 12) {
            ControlsDock(
                leading: .init(title: "Session", systemImage: "slider.horizontal.3") {},
                primary: .init(title: "Start focus", systemImage: "play.fill") {}
            )
            ControlsDock(
                leading: .init(title: "Reset", systemImage: "arrow.counterclockwise") {},
                primary: .init(title: "Resume", systemImage: "play.fill") {},
                trailing: .init(title: "Skip to break", systemImage: "forward.end.fill") {}
            )
        }
        .padding()
    }
    .preferredColorScheme(.dark)
}
