import SwiftUI

/// The timer or mode picker laid over the idle hourglass once it has slid aside.
///
/// The whole screen works the picker: drag up or down to turn the wheel, swipe back across to
/// confirm and close, tap a row to jump to it, or tap anywhere else to close.
struct IdlePanelOverlay: View {
    let panel: IdlePanel
    /// How far open, 0...1, so the picker fades and slides in with the glass.
    let openness: Double
    let isInteractive: Bool
    let phase: SessionPhase
    let modeRows: [WheelRow]
    let accent: Color
    @Binding var timerPosition: Double
    @Binding var modePosition: Double
    let onSwipeChanged: (CGFloat) -> Void
    let onSwipeEnded: (CGFloat) -> Void
    let onTimerSettled: (Int) -> Void
    let onModeSettled: (Int) -> Void
    let onClose: () -> Void

    static let timerRows = PomodoroSettings.minuteRange.map { WheelRow(title: "\($0):00") }

    @State private var dragAxis: Axis?
    @State private var wheelStart: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack {
                // Catches taps away from the wheel.
                Color.clear
                    .contentShape(.rect)
                    .onTapGesture(perform: onClose)

                VStack(spacing: 6) {
                    header
                    Spacer()
                }
                .padding(.top, 16)

                wheel
                    .frame(width: width / 2)
                    .position(x: panel == .timer ? width * 0.74 : width * 0.26, y: proxy.size.height / 2)
                    // Slides in from its own edge as the glass moves aside.
                    .offset(x: (panel == .timer ? 1 : -1) * CGFloat(1 - openness) * 60)
            }
        }
        .opacity(openness)
        .highPriorityGesture(drag, isEnabled: isInteractive)
        .allowsHitTesting(isInteractive)
        .sensoryFeedback(.selection, trigger: Int(timerPosition.rounded()))
        .sensoryFeedback(.selection, trigger: Int(modePosition.rounded()))
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape, onClose)
    }

    private var header: some View {
        VStack(spacing: 6) {
            Text(panel == .timer ? phase.title.uppercased() : "MODE")
                .font(.caption2.weight(.semibold))
                .tracking(2.5)
                .foregroundStyle(.white.opacity(0.7))
            Text(panel == .timer ? "Set the length" : "Choose what to start")
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.75))
            Label {
                Text("to confirm")
            } icon: {
                Text("Swipe")
                Image(systemName: panel == .timer ? "arrow.right" : "arrow.left")
            }
            .labelStyle(SwipeHintStyle())
            .font(.footnote)
            .foregroundStyle(.white.opacity(0.55))
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var wheel: some View {
        switch panel {
        case .timer:
            PickerWheel(
                position: timerPosition,
                rows: Self.timerRows,
                rowHeight: 50,
                fontSize: 40,
                plateWidth: 168,
                accent: accent,
                onSelect: { select($0, in: .timer) }
            )
            .accessibilityElement()
            .accessibilityLabel("\(phase.title) length")
            .accessibilityValue("\(Int(timerPosition.rounded()) + 1) minutes")
            .accessibilityAdjustableAction { adjust($0, in: .timer) }
        case .mode:
            PickerWheel(
                position: modePosition,
                rows: modeRows,
                rowHeight: 62,
                fontSize: 30,
                plateWidth: 170,
                accent: accent,
                onSelect: { select($0, in: .mode) }
            )
            .accessibilityElement()
            .accessibilityLabel("Mode")
            .accessibilityValue(modeRows[Int(modePosition.rounded()).clamped(to: 0...modeRows.count - 1)].title)
            .accessibilityAdjustableAction { adjust($0, in: .mode) }
        }
    }

    // MARK: - Gestures

    private var drag: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .global)
            .onChanged { value in
                if dragAxis == nil {
                    let isHorizontal = abs(value.translation.width) > abs(value.translation.height)
                    dragAxis = isHorizontal ? .horizontal : .vertical
                    wheelStart = currentPosition
                }
                if dragAxis == .horizontal {
                    onSwipeChanged(value.translation.width)
                } else {
                    setPosition(
                        WheelMotion.position(
                            start: wheelStart,
                            translation: value.translation.height,
                            rowHeight: rowHeight,
                            count: rowCount
                        )
                    )
                }
            }
            .onEnded { value in
                defer { dragAxis = nil }
                if dragAxis == .horizontal {
                    onSwipeEnded(value.predictedEndTranslation.width)
                } else {
                    let row = WheelMotion.settle(
                        start: wheelStart,
                        predictedTranslation: value.predictedEndTranslation.height,
                        rowHeight: rowHeight,
                        count: rowCount
                    )
                    select(row, in: panel)
                }
            }
    }

    private var rowHeight: CGFloat { panel == .timer ? 50 : 62 }
    private var rowCount: Int { panel == .timer ? Self.timerRows.count : modeRows.count }
    private var currentPosition: Double { panel == .timer ? timerPosition : modePosition }

    private func setPosition(_ position: Double) {
        if panel == .timer {
            timerPosition = position
        } else {
            modePosition = position
        }
    }

    /// Glides the wheel onto `row` and applies it.
    private func select(_ row: Int, in panel: IdlePanel) {
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .spring(duration: 0.45, bounce: 0.18)) {
            if panel == .timer {
                timerPosition = Double(row)
            } else {
                modePosition = Double(row)
            }
        }
        if panel == .timer {
            onTimerSettled(row)
        } else {
            onModeSettled(row)
        }
    }

    private func adjust(_ direction: AccessibilityAdjustmentDirection, in panel: IdlePanel) {
        let count = panel == .timer ? Self.timerRows.count : modeRows.count
        let current = Int((panel == .timer ? timerPosition : modePosition).rounded())
        // The mode list reads top to bottom, so "increment" moves down it; the timer counts up.
        let step = direction == .increment ? 1 : direction == .decrement ? -1 : 0
        select((current + step).clamped(to: 0...(count - 1)), in: panel)
    }
}

/// "Swipe → to confirm": icon group first, then the title.
private struct SwipeHintStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon
            configuration.title
        }
    }
}
