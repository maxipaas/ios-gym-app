import Foundation
import SwiftData
import IronmileCore

// Pläne (Phase 2) und Läufe (Phase 6) sind schon im Schema,
// damit spätere Phasen keine Datenmigration brauchen.

@Model
final class Plan {
    var id: UUID = UUID()
    var name: String = ""
    var notes: String = ""
    var createdAt: Date = Date()

    @Relationship(deleteRule: .cascade, inverse: \PlanDay.plan)
    var days: [PlanDay]? = []

    init(name: String = "") {
        self.id = UUID()
        self.name = name
        self.createdAt = Date()
    }

    var sortedDays: [PlanDay] { (days ?? []).sorted { $0.order < $1.order } }
}

@Model
final class PlanDay {
    var id: UUID = UUID()
    var name: String = ""
    var order: Int = 0
    var plan: Plan?

    @Relationship(deleteRule: .cascade, inverse: \PlanExercise.day)
    var exercises: [PlanExercise]? = []

    init(name: String = "", order: Int = 0) {
        self.id = UUID()
        self.name = name
        self.order = order
    }

    var sortedExercises: [PlanExercise] { (exercises ?? []).sorted { $0.order < $1.order } }
}

@Model
final class PlanExercise {
    var id: UUID = UUID()
    var order: Int = 0
    var targetSets: Int = 3
    var repLower: Int = 8
    var repUpper: Int = 12
    var restSeconds: Int = 120
    var exercise: Exercise?
    var day: PlanDay?

    init(order: Int = 0) {
        self.id = UUID()
        self.order = order
    }
}

@Model
final class Run {
    var id: UUID = UUID()
    var startedAt: Date = Date()
    var endedAt: Date?
    /// Bewegungszeit ohne Pausen, Sekunden.
    var duration: Double = 0
    /// Meter.
    var distance: Double = 0
    var elevationGain: Double = 0
    var notes: String = ""
    /// JSON-kodierte `[LocationSample]`.
    @Attribute(.externalStorage) var routeData: Data?

    init(startedAt: Date = Date()) {
        self.id = UUID()
        self.startedAt = startedAt
    }
}

extension Run {
    var route: [LocationSample] {
        routeData.flatMap { try? JSONDecoder().decode([LocationSample].self, from: $0) } ?? []
    }

    var averagePace: TimeInterval? { RunMath.pace(distance: distance, duration: duration) }

    var isFinished: Bool { endedAt != nil }

    /// Ohne Route, für Statistiken über viele Läufe.
    var summarySample: RunSample { RunSample(date: startedAt, distance: distance, duration: duration) }
}

enum AppSchema {
    static let models: [any PersistentModel.Type] = [
        Exercise.self, WorkoutSession.self, ExerciseEntry.self, SetEntry.self,
        Plan.self, PlanDay.self, PlanExercise.self, Run.self, BodyWeightEntry.self,
    ]
}
