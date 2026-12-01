import Foundation
import IronmileCore

/// Wochenvolumen und Erholung pro Muskel, aufbereitet für Heatmap und Analyse.
struct MuscleReport {
    /// Gewichtete Arbeitssätze der letzten 7 Tage (primär 1, Hilfsmuskel 0,5).
    let sets: [MuscleGroup: Double]
    /// 0 = gerade belastet, 1 = erholt.
    let recovery: [MuscleGroup: Double]
    let target: ClosedRange<Double>

    func sets(for muscle: MuscleGroup) -> Double { sets[muscle] ?? 0 }
    func recovery(for muscle: MuscleGroup) -> Double { recovery[muscle] ?? 1 }

    var trainedMuscleCount: Int { sets.values.filter { $0 > 0 }.count }

    /// Muskelgruppen, deren Muskeln alle erholt sind. Die am wenigsten trainierten zuerst.
    var readyFamilies: [MuscleFamily] {
        MuscleFamily.allCases
            .filter { family in
                MuscleGroup.allCases.filter { $0.family == family }.allSatisfy { recovery(for: $0) >= 0.95 }
            }
            .sorted { familySets($0) < familySets($1) }
    }

    /// Muskeln, die sich noch erholen, die frischesten zuerst.
    var recovering: [MuscleGroup] {
        MuscleGroup.allCases
            .filter { recovery(for: $0) < 0.95 }
            .sorted { recovery(for: $0) < recovery(for: $1) }
    }

    func familySets(_ family: MuscleFamily) -> Double {
        MuscleGroup.allCases.filter { $0.family == family }.reduce(0) { $0 + sets(for: $1) }
    }
}

@MainActor
enum MuscleService {
    static func report(sessions: [WorkoutSession], now: Date = Date()) -> MuscleReport {
        let work = muscleWork(sessions: sessions, since: now.addingTimeInterval(-7 * 86_400))
        return MuscleReport(
            sets: MuscleVolume.sets(from: work),
            recovery: MuscleVolume.recovery(work: work, now: now),
            target: MuscleVolume.defaultTarget
        )
    }

    /// Abgehakte Arbeitssätze je Übung aus abgeschlossenen Trainings ab `since`.
    static func muscleWork(sessions: [WorkoutSession], since: Date) -> [MuscleWork] {
        sessions
            .filter { $0.isFinished && $0.startedAt >= since }
            .flatMap { session in
                session.sortedEntries.compactMap { entry -> MuscleWork? in
                    guard let exercise = entry.exercise else { return nil }
                    let count = entry.sortedSets.filter { $0.isCompleted && $0.kind.countsAsWorking }.count
                    guard count > 0 else { return nil }
                    return MuscleWork(
                        primary: exercise.primaryMuscles,
                        secondary: exercise.secondaryMuscles,
                        workingSets: count,
                        date: session.startedAt
                    )
                }
            }
    }
}
