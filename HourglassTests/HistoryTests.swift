import Foundation
import SwiftData
import Testing

@testable import Hourglass

struct HistorySummaryTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    /// 2026-11-19 00:00 UTC.
    private let dayStart = Date(timeIntervalSince1970: 1_795_046_400)

    @Test func noSessionsMeansNoDays() {
        #expect(HistorySummary.days(from: [], calendar: calendar).isEmpty)
    }

    @Test func sessionsAreGroupedByDayNewestFirst() {
        let hour: TimeInterval = 60 * 60
        let sessions: [(endedAt: Date, duration: TimeInterval)] = [
            (dayStart.addingTimeInterval(-2 * hour), 25 * 60),  // the day before
            (dayStart.addingTimeInterval(9 * hour), 25 * 60),
            (dayStart.addingTimeInterval(10 * hour), 50 * 60),
        ]
        let days = HistorySummary.days(from: sessions, calendar: calendar)

        #expect(days.count == 2)
        #expect(days[0] == HistoryDay(day: dayStart, sessionCount: 2, focusMinutes: 75))
        #expect(days[1].day == dayStart.addingTimeInterval(-24 * hour))
        #expect(days[1].sessionCount == 1)
    }

    @Test func dayDescriptionIsPluralisedCorrectly() {
        let one = HistoryDay(day: dayStart, sessionCount: 1, focusMinutes: 25)
        let four = HistoryDay(day: dayStart, sessionCount: 4, focusMinutes: 100)
        #expect(HistorySummary.describe(one) == "1 session · 25 min")
        #expect(HistorySummary.describe(four) == "4 sessions · 100 min")
    }

    @Test func theChipLineSaysHowTodayIsGoing() {
        #expect(HistorySummary.chipLine(sessionCount: 0, focusMinutes: 0) == "Today · no sessions yet")
        #expect(HistorySummary.chipLine(sessionCount: 1, focusMinutes: 25) == "Today · 1 session · 25m")
        #expect(HistorySummary.chipLine(sessionCount: 3, focusMinutes: 75) == "Today · 3 sessions · 1h 15m")
    }

    @Test func theWeekIsTheLastSevenDaysEndingToday() {
        let hour: TimeInterval = 60 * 60
        let sessions: [(endedAt: Date, duration: TimeInterval)] = [
            (dayStart.addingTimeInterval(9 * hour), 25 * 60),
            (dayStart.addingTimeInterval(10 * hour), 50 * 60),
            (dayStart.addingTimeInterval(-24 * hour), 25 * 60),  // yesterday
            (dayStart.addingTimeInterval(-7 * 24 * hour), 25 * 60),  // a week ago, left out
        ]
        let week = HistorySummary.week(
            endingOn: dayStart.addingTimeInterval(12 * hour), from: sessions, calendar: calendar)

        #expect(week.count == 7)
        #expect(week[0].day == dayStart.addingTimeInterval(-6 * 24 * hour))
        #expect(week[6].day == dayStart)
        #expect(week.map(\.focusMinutes) == [0, 0, 0, 0, 0, 25, 75])
        #expect(week[6].sessionCount == 2)
    }
}

@MainActor
struct SwiftDataSessionHistoryTests {
    private let end = Date(timeIntervalSinceReferenceDate: 1_000_000)

    private func makeContext() throws -> ModelContext {
        let container = try ModelContainer(
            for: FocusSession.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        return ModelContext(container)
    }

    @Test func completedFocusSessionsAreSaved() throws {
        let context = try makeContext()
        SwiftDataSessionHistory(context: context)
            .record(CompletedPhase(phase: .focus, endedAt: end, duration: 25 * 60))

        let saved = try context.fetch(FetchDescriptor<FocusSession>())
        #expect(saved.count == 1)
        #expect(saved.first?.endedAt == end)
        #expect(saved.first?.duration == TimeInterval(25 * 60))
    }

    @Test(arguments: [SessionPhase.shortBreak, .longBreak])
    func breaksAreNotSaved(phase: SessionPhase) throws {
        let context = try makeContext()
        SwiftDataSessionHistory(context: context)
            .record(CompletedPhase(phase: phase, endedAt: end, duration: 5 * 60))
        #expect(try context.fetchCount(FetchDescriptor<FocusSession>()) == 0)
    }
}
