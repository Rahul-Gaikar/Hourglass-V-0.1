import SwiftData
import SwiftUI

/// This week's focus as a bottom sheet: a bar for each day, then the sessions of the day picked
/// (today to begin with). Dragging the top down, tapping off it or Close puts it away.
struct HistorySheet<Drag: Gesture>: View {
    /// Attached to the top of the sheet, so the list below still scrolls.
    let dragGesture: Drag
    let onDone: () -> Void

    @Query private var sessions: [FocusSession]
    @State private var selectedDay: Date
    /// The chart and list's own height, so the sheet is only as tall as they need.
    @State private var contentHeight: CGFloat = 0
    private let today: Date

    init(dragGesture: Drag, now: Date = .now, onDone: @escaping () -> Void) {
        self.dragGesture = dragGesture
        self.onDone = onDone
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let weekStart = calendar.date(byAdding: .day, value: -6, to: today) ?? today
        self.today = today
        _selectedDay = State(initialValue: today)
        _sessions = Query(
            filter: #Predicate<FocusSession> { $0.endedAt >= weekStart },
            sort: \.endedAt,
            order: .reverse
        )
    }

    private var week: [HistoryDay] {
        HistorySummary.week(endingOn: today, from: sessions.map { ($0.endedAt, $0.duration) })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .contentShape(.rect)
                .gesture(dragGesture)

            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    chart
                    dayList
                }
                .padding(.bottom, 32)
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { contentHeight = $0 }
            }
            // Hugs its content, and scrolls only when there's more than the screen can show.
            .frame(maxHeight: contentHeight == 0 ? nil : contentHeight)
            .scrollBounceBehavior(.basedOnSize)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, alignment: .top)
        .background {
            Color.clear
                .glassEffect(
                    .regular, in: ConcentricRectangle(corners: .concentric(minimum: .fixed(32)), isUniform: true)
                )
                .ignoresSafeArea(edges: .bottom)
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule()
                .fill(.white.opacity(0.3))
                .frame(width: 36, height: 5)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)
                .accessibilityHidden(true)
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("History")
                        .font(.largeTitle.weight(.bold))
                        .accessibilityAddTraits(.isHeader)
                    Text(weekLine)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.6))
                }
                Spacer()
                Button("Close", systemImage: "xmark", action: onDone)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .controlSize(.large)
            }
            .padding(.top, 14)
            .padding(.bottom, 24)
        }
    }

    private var weekLine: String {
        let minutes = week.reduce(0) { $0 + $1.focusMinutes }
        let count = week.reduce(0) { $0 + $1.sessionCount }
        guard count > 0 else { return "Last 7 days · nothing yet" }
        return "Last 7 days · \(HistorySummary.duration(minutes: minutes)) · \(HistorySummary.sessions(count))"
    }

    // MARK: - Week chart

    private static var barMaxHeight: CGFloat { 120 }

    private var chart: some View {
        let most = max(week.map(\.focusMinutes).max() ?? 0, 1)
        return HStack(alignment: .bottom, spacing: 8) {
            ForEach(week) { day in
                bar(for: day, most: most)
            }
        }
    }

    private func bar(for day: HistoryDay, most: Int) -> some View {
        let isToday = day.day == today
        let isSelected = day.day == selectedDay
        let height = Self.barMaxHeight * CGFloat(day.focusMinutes) / CGFloat(most)
        return Button {
            withAnimation(.snappy) { selectedDay = day.day }
        } label: {
            VStack(spacing: 6) {
                Text(HistorySummary.duration(minutes: day.focusMinutes))
                    .font(.caption2.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                RoundedRectangle(cornerRadius: 8)
                    .fill(
                        day.focusMinutes > 0
                            ? AnyShapeStyle(LiquidPalette.forPhase(.focus).surface.gradient)
                            : AnyShapeStyle(.white.opacity(0.15))
                    )
                    .frame(height: max(height, 3))
                    .overlay {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 8).strokeBorder(.white, lineWidth: 2)
                        }
                    }
                Text(isToday ? "Today" : day.day.formatted(.dateTime.weekday(.narrow)))
                    .font(.caption.weight(isSelected ? .bold : .regular))
                    .foregroundStyle(.white.opacity(isSelected ? 1 : 0.6))
                    .lineLimit(1)
                    .fixedSize()
            }
            .frame(maxWidth: .infinity)
            .frame(height: Self.barMaxHeight + 50, alignment: .bottom)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(day.day.formatted(.dateTime.weekday(.wide)))
        .accessibilityValue(HistorySummary.describe(day))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: isSelected) { _, selected in selected }
    }

    // MARK: - The picked day

    private var sessionsOnSelectedDay: [FocusSession] {
        let calendar = Calendar.current
        return sessions.filter { calendar.isDate($0.endedAt, inSameDayAs: selectedDay) }
    }

    private var dayList: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(selectedDay == today ? "Today" : selectedDay.formatted(.dateTime.weekday(.wide)))
                .font(.title3.weight(.semibold))
                .padding(.bottom, 10)
                .accessibilityAddTraits(.isHeader)

            let daySessions = sessionsOnSelectedDay
            if daySessions.isEmpty {
                Divider().overlay(.white.opacity(0.15))
                Text(
                    selectedDay == today
                        ? "No sessions yet. Turn the hourglass over to start one." : "No sessions this day."
                )
                .font(.callout)
                .foregroundStyle(.white.opacity(0.6))
                .padding(.vertical, 14)
            } else {
                ForEach(daySessions) { session in
                    Divider().overlay(.white.opacity(0.15))
                    HStack {
                        Text(timeRange(of: session))
                            .monospacedDigit()
                        Spacer()
                        Text("Focus · \(Int((session.duration / 60).rounded())) min")
                            .foregroundStyle(.white.opacity(0.65))
                    }
                    .font(.callout)
                    .padding(.vertical, 14)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func timeRange(of session: FocusSession) -> String {
        let start = session.endedAt.addingTimeInterval(-session.duration)
        let style = Date.FormatStyle(date: .omitted, time: .shortened)
        return "\(start.formatted(style)) – \(session.endedAt.formatted(style))"
    }
}

#Preview {
    HistorySheet(dragGesture: DragGesture(), onDone: {})
        .modelContainer(for: FocusSession.self, inMemory: true)
        .preferredColorScheme(.dark)
}
