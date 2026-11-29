import Foundation
import SwiftData
import IronmileCore

enum Equipment: String, CaseIterable, Codable, Identifiable {
    case barbell, dumbbell, machine, cable, bodyweight, kettlebell, ezBar, smith, band, other

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .barbell: "Langhantel"
        case .dumbbell: "Kurzhantel"
        case .machine: "Maschine"
        case .cable: "Kabelzug"
        case .bodyweight: "Körpergewicht"
        case .kettlebell: "Kettlebell"
        case .ezBar: "SZ-Stange"
        case .smith: "Multipresse"
        case .band: "Band"
        case .other: "Sonstiges"
        }
    }
}

enum Mechanic: String, CaseIterable, Codable, Identifiable {
    case compound, isolation

    var id: String { rawValue }
    var displayName: String { self == .compound ? "Grundübung" : "Isolation" }
}

enum TrackingType: String, CaseIterable, Codable, Identifiable {
    case weightReps, bodyweightReps, assistedReps, duration

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .weightReps: "Gewicht × Wiederholungen"
        case .bodyweightReps: "Körpergewicht (+ Zusatzgewicht)"
        case .assistedReps: "Unterstützt (− Gewicht)"
        case .duration: "Dauer"
        }
    }

    var weightLabel: String {
        switch self {
        case .weightReps: "kg"
        case .bodyweightReps: "+kg"
        case .assistedReps: "−kg"
        case .duration: ""
        }
    }

    var repsLabel: String { self == .duration ? "Sek." : "Wdh." }
    var hasWeight: Bool { self != .duration }
}

// Alle Properties haben Defaults und alle Beziehungen sind optional,
// damit sich später iCloud-Sync (CloudKit) ohne Migration einschalten lässt.

@Model
final class Exercise {
    var id: UUID = UUID()
    var seedKey: String?
    var name: String = ""
    var primaryMusclesRaw: [String] = []
    var secondaryMusclesRaw: [String] = []
    var equipmentRaw: String = Equipment.barbell.rawValue
    var mechanicRaw: String = Mechanic.compound.rawValue
    var trackingRaw: String = TrackingType.weightReps.rawValue
    var defaultRestSeconds: Int = 120
    var weightStep: Double = 2.5
    var repRangeLower: Int = 8
    var repRangeUpper: Int = 12
    var isCustom: Bool = false
    var notes: String = ""
    var createdAt: Date = Date()

    @Relationship(deleteRule: .nullify, inverse: \ExerciseEntry.exercise)
    var entries: [ExerciseEntry]? = []

    @Relationship(deleteRule: .nullify, inverse: \PlanExercise.exercise)
    var planExercises: [PlanExercise]? = []

    init(name: String = "", isCustom: Bool = true) {
        self.id = UUID()
        self.name = name
        self.isCustom = isCustom
        self.createdAt = Date()
    }

    var primaryMuscles: [MuscleGroup] {
        get { primaryMusclesRaw.compactMap(MuscleGroup.init(rawValue:)) }
        set { primaryMusclesRaw = newValue.map(\.rawValue) }
    }

    var secondaryMuscles: [MuscleGroup] {
        get { secondaryMusclesRaw.compactMap(MuscleGroup.init(rawValue:)) }
        set { secondaryMusclesRaw = newValue.map(\.rawValue) }
    }

    var equipment: Equipment {
        get { Equipment(rawValue: equipmentRaw) ?? .other }
        set { equipmentRaw = newValue.rawValue }
    }

    var mechanic: Mechanic {
        get { Mechanic(rawValue: mechanicRaw) ?? .compound }
        set { mechanicRaw = newValue.rawValue }
    }

    var tracking: TrackingType {
        get { TrackingType(rawValue: trackingRaw) ?? .weightReps }
        set { trackingRaw = newValue.rawValue }
    }

    var repRange: RepRange { RepRange(lower: repRangeLower, upper: repRangeUpper) }

    var family: MuscleFamily? { primaryMuscles.first?.family }

    var muscleSummary: String {
        primaryMuscles.map(\.displayName).joined(separator: ", ")
    }
}
