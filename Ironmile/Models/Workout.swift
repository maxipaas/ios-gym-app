import Foundation
import SwiftData
import IronmileCore

@Model
final class WorkoutSession {
    var id: UUID = UUID()
    var title: String = "Training"
    var startedAt: Date = Date()
    var endedAt: Date?
    var notes: String = ""
    var bodyweight: Double?
    var planDayID: UUID?

    @Relationship(deleteRule: .cascade, inverse: \ExerciseEntry.session)
    var entries: [ExerciseEntry]? = []

    init(title: String = "Training", startedAt: Date = Date()) {
        self.id = UUID()
        self.title = title
        self.startedAt = startedAt
    }

    var isFinished: Bool { endedAt != nil }

    var sortedEntries: [ExerciseEntry] {
        (entries ?? []).sorted { $0.order < $1.order }
    }

    var duration: TimeInterval {
        (endedAt ?? Date()).timeIntervalSince(startedAt)
    }

    var completedWorkingSets: [SetEntry] {
        sortedEntries.flatMap(\.sortedSets).filter { $0.isCompleted && $0.kind.countsAsWorking }
    }

    var totalVolume: Double {
        completedWorkingSets.reduce(0) { $0 + $1.weight * Double($1.reps) }
    }

    var nextEntryOrder: Int {
        ((entries ?? []).map(\.order).max() ?? -1) + 1
    }
}

@Model
final class ExerciseEntry {
    var id: UUID = UUID()
    var order: Int = 0
    var supersetGroup: Int?
    var notes: String = ""
    /// Pause aus dem Plan; sonst gilt die Standardpause der Übung.
    var restSeconds: Int?
    /// Wiederholungsziel aus dem Plan (z. B. 6–10).
    var targetRepsLower: Int?
    var targetRepsUpper: Int?
    var exercise: Exercise?
    var session: WorkoutSession?

    @Relationship(deleteRule: .cascade, inverse: \SetEntry.entry)
    var sets: [SetEntry]? = []

    init(order: Int = 0) {
        self.id = UUID()
        self.order = order
    }

    var sortedSets: [SetEntry] {
        (sets ?? []).sorted { $0.order < $1.order }
    }

    var nextSetOrder: Int {
        ((sets ?? []).map(\.order).max() ?? -1) + 1
    }

    var effectiveRestSeconds: Int {
        restSeconds ?? exercise?.defaultRestSeconds ?? 120
    }

    var targetText: String? {
        guard let lower = targetRepsLower, let upper = targetRepsUpper else { return nil }
        return lower == upper ? "Ziel \(lower) Wdh." : "Ziel \(lower)–\(upper) Wdh."
    }

    /// Abgeschlossene Sätze als Rechen-Stichprobe für IronmileCore.
    var sample: SessionSample? {
        guard let date = session?.startedAt else { return nil }
        let done = sortedSets.filter(\.isCompleted).map(\.sample)
        return done.isEmpty ? nil : SessionSample(date: date, sets: done)
    }
}

@Model
final class SetEntry {
    var id: UUID = UUID()
    var order: Int = 0
    var weight: Double = 0
    var reps: Int = 0
    var rir: Int?
    var kindRaw: String = SetKind.working.rawValue
    var isCompleted: Bool = false
    var completedAt: Date?
    var entry: ExerciseEntry?

    init(order: Int = 0, weight: Double = 0, reps: Int = 0, kind: SetKind = .working) {
        self.id = UUID()
        self.order = order
        self.weight = weight
        self.reps = reps
        self.kindRaw = kind.rawValue
    }

    var kind: SetKind {
        get { SetKind(rawValue: kindRaw) ?? .working }
        set { kindRaw = newValue.rawValue }
    }

    var sample: SetSample {
        SetSample(weight: weight, reps: reps, kind: kind, rir: rir)
    }
}
