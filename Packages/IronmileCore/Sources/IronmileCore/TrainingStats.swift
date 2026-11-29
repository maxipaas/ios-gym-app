import Foundation

/// Ein abgeschlossenes Training in Kurzform, für Wochen-Statistiken.
public struct WorkoutSummarySample: Hashable, Sendable {
    public var date: Date
    public var workingSets: Int
    public var volume: Double

    public init(date: Date, workingSets: Int, volume: Double) {
        self.date = date
        self.workingSets = workingSets
        self.volume = volume
    }
}

public struct WeekTotal: Hashable, Sendable, Identifiable {
    public var weekStart: Date
    public var workouts: Int
    public var sets: Int
    public var volume: Double

    public var id: Date { weekStart }
}

public enum TrainingStats {
    /// Summen pro Kalenderwoche (Montag bis Sonntag), älteste zuerst, inklusive leerer Wochen.
    public static func weeklyTotals(
        _ samples: [WorkoutSummarySample],
        weeks: Int,
        endingAt now: Date,
        calendar: Calendar = .current
    ) -> [WeekTotal] {
        var cal = calendar
        cal.firstWeekday = 2
        guard weeks > 0, let currentWeek = cal.dateInterval(of: .weekOfYear, for: now)?.start else { return [] }

        var totals: [Date: WeekTotal] = [:]
        var starts: [Date] = []
        for offset in stride(from: weeks - 1, through: 0, by: -1) {
            guard let start = cal.date(byAdding: .weekOfYear, value: -offset, to: currentWeek) else { continue }
            starts.append(start)
            totals[start] = WeekTotal(weekStart: start, workouts: 0, sets: 0, volume: 0)
        }
        for sample in samples {
            guard let start = cal.dateInterval(of: .weekOfYear, for: sample.date)?.start,
                  var total = totals[start] else { continue }
            total.workouts += 1
            total.sets += sample.workingSets
            total.volume += sample.volume
            totals[start] = total
        }
        return starts.compactMap { totals[$0] }
    }
}

/// Ein Training, in dem eine Übung einen Rekord gebrochen hat.
public struct RecordEvent: Hashable, Sendable {
    public var date: Date
    /// Der stärkste Rekordsatz des Trainings.
    public var set: SetSample
    public var kinds: [RecordKind]
}

extension RecordKind {
    /// Reihenfolge, in der Rekorde hervorgehoben werden.
    public var priority: Int {
        switch self {
        case .bestOneRepMax: 0
        case .heaviestWeight: 1
        case .mostRepsAtWeight: 2
        case .bestSetVolume: 3
        }
    }
}

extension PRDetector {
    /// Rekorde im Zeitverlauf: pro Training höchstens ein Ereignis, verglichen mit allen
    /// früheren Trainings. Das erste Training setzt die Messlatte und zählt nicht.
    public static func timeline(
        _ sessions: [SessionSample],
        kinds: Set<RecordKind> = [.heaviestWeight, .bestOneRepMax]
    ) -> [RecordEvent] {
        var previous: [SetSample] = []
        var events: [RecordEvent] = []
        for session in sessions.sorted(by: { $0.date < $1.date }) {
            var found: Set<RecordKind> = []
            var bestSet: SetSample?
            for set in session.workingSets {
                let broken = newRecords(for: set, previous: previous).filter(kinds.contains)
                guard !broken.isEmpty else { continue }
                found.formUnion(broken)
                let score = OneRepMax.estimate(set) ?? set.weight
                if score > (bestSet.flatMap { OneRepMax.estimate($0) ?? $0.weight } ?? -1) {
                    bestSet = set
                }
            }
            if let bestSet {
                events.append(RecordEvent(
                    date: session.date,
                    set: bestSet,
                    kinds: found.sorted { $0.priority < $1.priority }
                ))
            }
            previous += session.workingSets
        }
        return events
    }
}
