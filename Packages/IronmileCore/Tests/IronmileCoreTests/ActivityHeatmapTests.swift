import Foundation
import Testing
@testable import IronmileCore

@Suite("ActivityHeatmap")
struct ActivityHeatmapTests {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        c.firstWeekday = 2 // Montag
        return c
    }

    private func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d))!
    }

    @Test func gridStartsOnMondayAndHidesFuture() {
        // Mittwoch, 26.11.2025
        let today = day(2025, 11, 26)
        let weeks = ActivityHeatmap.weeks(endingAt: today, weekCount: 2, strength: [:], runs: [:], calendar: calendar)
        #expect(weeks.count == 2)
        #expect(weeks[0][0]?.date == day(2025, 11, 17)) // Montag der Vorwoche
        #expect(weeks[1][2]?.date == today)
        #expect(weeks[1][3] == nil) // Donnerstag liegt in der Zukunft
    }

    @Test func classifiesKinds() {
        let today = day(2025, 11, 26)
        let weeks = ActivityHeatmap.weeks(
            endingAt: today, weekCount: 1,
            strength: [day(2025, 11, 24): 12, day(2025, 11, 26): 4],
            runs: [day(2025, 11, 25): 5000, day(2025, 11, 26): 12000],
            calendar: calendar
        )
        let row = weeks[0]
        #expect(row[0]?.kind == .strength)
        #expect(row[0]?.level == 2)
        #expect(row[1]?.kind == .run)
        #expect(row[1]?.level == 2)
        #expect(row[2]?.kind == .both)
        #expect(row[2]?.level == 4)
    }

    @Test func levels() {
        #expect(ActivityHeatmap.strengthLevel(sets: 0) == 0)
        #expect(ActivityHeatmap.strengthLevel(sets: 9) == 1)
        #expect(ActivityHeatmap.strengthLevel(sets: 30) == 4)
        #expect(ActivityHeatmap.runLevel(meters: 2999) == 1)
        #expect(ActivityHeatmap.runLevel(meters: 10000) == 4)
    }

    @Test func streakIgnoresEmptyCurrentWeek() {
        let today = day(2025, 11, 24) // Montag, aktuelle Woche noch leer
        let weeks = ActivityHeatmap.weeks(
            endingAt: today, weekCount: 5,
            strength: [day(2025, 11, 18): 10, day(2025, 11, 11): 10],
            runs: [day(2025, 10, 28): 3000],
            calendar: calendar
        )
        #expect(ActivityHeatmap.weekStreak(weeks) == 2)
    }
}
