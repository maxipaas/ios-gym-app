import Foundation

public enum ActivityKind: String, Sendable {
    case none, strength, run, both
}

/// Ein Tag in der Aktivitätsübersicht.
public struct ActivityDay: Hashable, Sendable, Identifiable {
    public var date: Date
    public var strengthSets: Int
    public var runMeters: Double

    public init(date: Date, strengthSets: Int, runMeters: Double) {
        self.date = date
        self.strengthSets = strengthSets
        self.runMeters = runMeters
    }

    public var id: Date { date }

    public var kind: ActivityKind {
        switch (strengthSets > 0, runMeters > 0) {
        case (true, true): .both
        case (true, false): .strength
        case (false, true): .run
        case (false, false): .none
        }
    }

    /// Intensität 0–4 (wie bei GitHub). Bei beidem zählt der höhere Wert.
    public var level: Int {
        max(ActivityHeatmap.strengthLevel(sets: strengthSets), ActivityHeatmap.runLevel(meters: runMeters))
    }
}

/// Wochenraster für eine Heatmap: eine Spalte pro Woche, sieben Zeilen (Wochentage).
public enum ActivityHeatmap {
    public static func strengthLevel(sets: Int) -> Int {
        switch sets {
        case ..<1: 0
        case ..<10: 1
        case ..<18: 2
        case ..<26: 3
        default: 4
        }
    }

    public static func runLevel(meters: Double) -> Int {
        switch meters {
        case ..<1: 0
        case ..<3000: 1
        case ..<6000: 2
        case ..<10000: 3
        default: 4
        }
    }

    /// - Parameters:
    ///   - strength: Arbeitssätze pro Tag (Schlüssel: Tagesbeginn).
    ///   - runs: Laufmeter pro Tag (Schlüssel: Tagesbeginn).
    /// - Returns: `weekCount` Spalten mit je 7 Tagen. Tage nach `today` sind `nil`.
    public static func weeks(
        endingAt today: Date,
        weekCount: Int,
        strength: [Date: Int],
        runs: [Date: Double],
        calendar: Calendar = .current
    ) -> [[ActivityDay?]] {
        guard weekCount > 0,
              let currentWeek = calendar.dateInterval(of: .weekOfYear, for: today)?.start,
              let firstWeek = calendar.date(byAdding: .day, value: -7 * (weekCount - 1), to: currentWeek)
        else { return [] }

        let lastDay = calendar.startOfDay(for: today)
        return (0..<weekCount).map { week in
            (0..<7).map { weekday -> ActivityDay? in
                guard let date = calendar.date(byAdding: .day, value: week * 7 + weekday, to: firstWeek),
                      date <= lastDay
                else { return nil }
                return ActivityDay(date: date, strengthSets: strength[date] ?? 0, runMeters: runs[date] ?? 0)
            }
        }
    }

    /// Aufeinanderfolgende Wochen mit mindestens einem aktiven Tag, bis einschließlich
    /// der aktuellen Woche. Ist die aktuelle Woche noch leer, zählt ab der Vorwoche.
    public static func weekStreak(_ weeks: [[ActivityDay?]]) -> Int {
        let active = weeks.map { $0.contains { $0.map { $0.kind != .none } ?? false } }
        var streak = 0
        var index = active.count - 1
        if index >= 0, !active[index] { index -= 1 }
        while index >= 0, active[index] {
            streak += 1
            index -= 1
        }
        return streak
    }
}
