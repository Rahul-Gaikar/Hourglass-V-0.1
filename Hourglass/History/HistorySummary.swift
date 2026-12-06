import Foundation

/// Focus sessions completed on one calendar day.
struct HistoryDay: Equatable, Identifiable, Sendable {
    /// Start of the day.
    let day: Date
    let sessionCount: Int
    let focusMinutes: Int

    var id: Date {
        day
    }
}

enum HistorySummary {
    /// Groups sessions by calendar day, newest day first. Days with no sessions are left out.
    static func days(
        from sessions: [(endedAt: Date, duration: TimeInterval)],
        calendar: Calendar = .current
    ) -> [HistoryDay] {
        let byDay = Dictionary(grouping: sessions) { calendar.startOfDay(for: $0.endedAt) }
        return byDay.map { day, sessions in
            let seconds = sessions.reduce(0) { $0 + $1.duration }
            return HistoryDay(day: day, sessionCount: sessions.count, focusMinutes: Int((seconds / 60).rounded()))
        }
        .sorted { $0.day > $1.day }
    }

    /// "No sessions yet", "1 session · 25m focused", "3 sessions · 1h 15m focused".
    static func todayLine(sessionCount: Int, focusMinutes: Int) -> String {
        guard sessionCount > 0 else { return "No sessions yet" }
        return "\(sessions(sessionCount)) · \(duration(minutes: focusMinutes)) focused"
    }

    /// For the chip over the dock: "Today · no sessions yet", "Today · 3 sessions · 1h 15m".
    static func chipLine(sessionCount: Int, focusMinutes: Int) -> String {
        guard sessionCount > 0 else { return "Today · no sessions yet" }
        return "Today · \(sessions(sessionCount)) · \(duration(minutes: focusMinutes))"
    }

    /// "1 session", "3 sessions".
    static func sessions(_ count: Int) -> String {
        count == 1 ? "1 session" : "\(count) sessions"
    }

    /// "0m", "25m", "2h", "1h 15m".
    static func duration(minutes: Int) -> String {
        let hours = minutes / 60
        let rest = minutes % 60
        return hours == 0 ? "\(rest)m" : rest == 0 ? "\(hours)h" : "\(hours)h \(rest)m"
    }

    /// The seven days ending with the day of `now`, oldest first, with the focus done on each.
    /// Days with nothing are zero.
    static func week(
        endingOn now: Date,
        from sessions: [(endedAt: Date, duration: TimeInterval)],
        calendar: Calendar = .current
    ) -> [HistoryDay] {
        let today = calendar.startOfDay(for: now)
        let byDay = Dictionary(uniqueKeysWithValues: days(from: sessions, calendar: calendar).map { ($0.day, $0) })
        return (-6...0).map { offset in
            let day = calendar.date(byAdding: .day, value: offset, to: today) ?? today
            return byDay[day] ?? HistoryDay(day: day, sessionCount: 0, focusMinutes: 0)
        }
    }

    /// "1 session · 25 min", "4 sessions · 100 min".
    static func describe(_ day: HistoryDay) -> String {
        let sessions = day.sessionCount == 1 ? "1 session" : "\(day.sessionCount) sessions"
        return "\(sessions) · \(day.focusMinutes) min"
    }
}
