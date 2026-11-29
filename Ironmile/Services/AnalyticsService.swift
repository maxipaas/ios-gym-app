import Foundation
import SwiftData
import IronmileCore

/// Kraftentwicklung einer Übung, aufbereitet für die Analyse.
struct ExerciseProgress: Identifiable {
    let exercise: Exercise
    let history: [SessionSample]
    let bests: [DatedValue]
    let forecast: StrengthForecast?

    var id: UUID { exercise.id }
    var current: Double? { forecast?.currentEstimate ?? bests.last?.value }
    var lastTrained: Date? { history.last?.date }
}

struct RecordFeedItem: Identifiable {
    let exercise: Exercise
    let event: RecordEvent

    var id: String { "\(exercise.id)-\(event.date.timeIntervalSince1970)" }
}

@MainActor
enum AnalyticsService {
    /// Alle Übungen mit Gewicht, die schon trainiert wurden, zuletzt trainierte zuerst.
    static func progress(for exercises: [Exercise]) -> [ExerciseProgress] {
        exercises
            .filter { $0.tracking == .weightReps }
            .compactMap { exercise -> ExerciseProgress? in
                let history = WorkoutService.history(for: exercise)
                let bests = OneRepMax.sessionBests(history)
                guard !bests.isEmpty else { return nil }
                return ExerciseProgress(
                    exercise: exercise,
                    history: history,
                    bests: bests,
                    forecast: StrengthForecast.make(history: bests, now: Date())
                )
            }
            .sorted { ($0.lastTrained ?? .distantPast) > ($1.lastTrained ?? .distantPast) }
    }

    /// Neueste Rekorde über alle Übungen.
    static func recentRecords(_ progress: [ExerciseProgress], days: Int = 60, limit: Int = 5) -> [RecordFeedItem] {
        let cutoff = Date().addingTimeInterval(-Double(days) * 86_400)
        return progress
            .flatMap { item in
                PRDetector.timeline(item.history)
                    .filter { $0.date >= cutoff }
                    .map { RecordFeedItem(exercise: item.exercise, event: $0) }
            }
            .sorted { $0.event.date > $1.event.date }
            .prefix(limit)
            .map { $0 }
    }

    static func weeklyTotals(_ sessions: [WorkoutSession], weeks: Int = 12) -> [WeekTotal] {
        let samples = sessions.filter(\.isFinished).map {
            WorkoutSummarySample(date: $0.startedAt, workingSets: $0.completedWorkingSets.count, volume: $0.totalVolume)
        }
        return TrainingStats.weeklyTotals(samples, weeks: weeks, endingAt: Date())
    }

    /// Welche Rekorde bricht ein gerade abgehakter Satz? Verglichen wird mit allen früheren
    /// Trainings und den vorherigen Sätzen derselben Übung in diesem Training.
    static func records(for set: SetEntry, in entry: ExerciseEntry, previous: [SetSample]) -> [RecordKind] {
        guard set.isCompleted, let tracking = entry.exercise?.tracking else { return [] }
        let earlier = entry.sortedSets
            .filter { $0.isCompleted && $0.order < set.order }
            .map(\.sample)
        let kinds = PRDetector.newRecords(for: set.sample, previous: previous + earlier)
        switch tracking {
        case .weightReps: return kinds.sorted { $0.priority < $1.priority }
        case .bodyweightReps: return kinds.filter { $0 == .mostRepsAtWeight }
        case .assistedReps, .duration: return []
        }
    }
}
