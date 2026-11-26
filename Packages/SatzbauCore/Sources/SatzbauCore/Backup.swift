import Foundation

// Austauschformat für Backups. Unabhängig von SwiftData, damit es testbar
// und über App-Versionen hinweg stabil bleibt.

public struct BackupFile: Codable, Equatable, Sendable {
    public static let currentVersion = 1

    public var version: Int
    public var exportedAt: Date
    public var exercises: [ExerciseDTO]
    public var workouts: [WorkoutDTO]
    public var plans: [PlanDTO]
    public var runs: [RunDTO]
    /// Seit Phase 3. Ältere Backups haben das Feld nicht.
    public var bodyWeights: [BodyWeightDTO]

    public init(
        version: Int = BackupFile.currentVersion,
        exportedAt: Date = Date(),
        exercises: [ExerciseDTO] = [],
        workouts: [WorkoutDTO] = [],
        plans: [PlanDTO] = [],
        runs: [RunDTO] = [],
        bodyWeights: [BodyWeightDTO] = []
    ) {
        self.version = version
        self.exportedAt = exportedAt
        self.exercises = exercises
        self.workouts = workouts
        self.plans = plans
        self.runs = runs
        self.bodyWeights = bodyWeights
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decode(Int.self, forKey: .version)
        exportedAt = try c.decode(Date.self, forKey: .exportedAt)
        exercises = try c.decode([ExerciseDTO].self, forKey: .exercises)
        workouts = try c.decode([WorkoutDTO].self, forKey: .workouts)
        plans = try c.decode([PlanDTO].self, forKey: .plans)
        runs = try c.decode([RunDTO].self, forKey: .runs)
        bodyWeights = try c.decodeIfPresent([BodyWeightDTO].self, forKey: .bodyWeights) ?? []
    }
}

public struct BodyWeightDTO: Codable, Equatable, Sendable {
    public var id: UUID
    public var date: Date
    public var weight: Double

    public init(id: UUID, date: Date, weight: Double) {
        self.id = id
        self.date = date
        self.weight = weight
    }
}

public struct ExerciseDTO: Codable, Equatable, Sendable {
    public var id: UUID
    public var seedKey: String?
    public var name: String
    public var primaryMuscles: [String]
    public var secondaryMuscles: [String]
    public var equipment: String
    public var mechanic: String
    public var tracking: String
    public var defaultRestSeconds: Int
    public var weightStep: Double
    public var repRangeLower: Int
    public var repRangeUpper: Int
    public var isCustom: Bool
    public var notes: String

    public init(id: UUID, seedKey: String?, name: String, primaryMuscles: [String], secondaryMuscles: [String], equipment: String, mechanic: String, tracking: String, defaultRestSeconds: Int, weightStep: Double, repRangeLower: Int, repRangeUpper: Int, isCustom: Bool, notes: String) {
        self.id = id
        self.seedKey = seedKey
        self.name = name
        self.primaryMuscles = primaryMuscles
        self.secondaryMuscles = secondaryMuscles
        self.equipment = equipment
        self.mechanic = mechanic
        self.tracking = tracking
        self.defaultRestSeconds = defaultRestSeconds
        self.weightStep = weightStep
        self.repRangeLower = repRangeLower
        self.repRangeUpper = repRangeUpper
        self.isCustom = isCustom
        self.notes = notes
    }
}

public struct WorkoutDTO: Codable, Equatable, Sendable {
    public var id: UUID
    public var title: String
    public var startedAt: Date
    public var endedAt: Date?
    public var notes: String
    public var bodyweight: Double?
    public var planDayID: UUID?
    public var entries: [EntryDTO]

    public init(id: UUID, title: String, startedAt: Date, endedAt: Date?, notes: String, bodyweight: Double?, planDayID: UUID?, entries: [EntryDTO]) {
        self.id = id
        self.title = title
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.notes = notes
        self.bodyweight = bodyweight
        self.planDayID = planDayID
        self.entries = entries
    }
}

public struct EntryDTO: Codable, Equatable, Sendable {
    public var id: UUID
    public var order: Int
    public var exerciseID: UUID?
    public var supersetGroup: Int?
    public var notes: String
    public var sets: [SetDTO]
    // Seit Phase 2, in älteren Backups nicht vorhanden.
    public var restSeconds: Int?
    public var targetRepsLower: Int?
    public var targetRepsUpper: Int?

    public init(id: UUID, order: Int, exerciseID: UUID?, supersetGroup: Int?, notes: String, sets: [SetDTO],
                restSeconds: Int? = nil, targetRepsLower: Int? = nil, targetRepsUpper: Int? = nil) {
        self.id = id
        self.order = order
        self.exerciseID = exerciseID
        self.supersetGroup = supersetGroup
        self.notes = notes
        self.sets = sets
        self.restSeconds = restSeconds
        self.targetRepsLower = targetRepsLower
        self.targetRepsUpper = targetRepsUpper
    }
}

public struct SetDTO: Codable, Equatable, Sendable {
    public var id: UUID
    public var order: Int
    public var weight: Double
    public var reps: Int
    public var rir: Int?
    public var kind: String
    public var isCompleted: Bool
    public var completedAt: Date?

    public init(id: UUID, order: Int, weight: Double, reps: Int, rir: Int?, kind: String, isCompleted: Bool, completedAt: Date?) {
        self.id = id
        self.order = order
        self.weight = weight
        self.reps = reps
        self.rir = rir
        self.kind = kind
        self.isCompleted = isCompleted
        self.completedAt = completedAt
    }
}

public struct PlanDTO: Codable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var notes: String
    public var createdAt: Date
    public var days: [PlanDayDTO]

    public init(id: UUID, name: String, notes: String, createdAt: Date, days: [PlanDayDTO]) {
        self.id = id
        self.name = name
        self.notes = notes
        self.createdAt = createdAt
        self.days = days
    }
}

public struct PlanDayDTO: Codable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var order: Int
    public var exercises: [PlanExerciseDTO]

    public init(id: UUID, name: String, order: Int, exercises: [PlanExerciseDTO]) {
        self.id = id
        self.name = name
        self.order = order
        self.exercises = exercises
    }
}

public struct PlanExerciseDTO: Codable, Equatable, Sendable {
    public var id: UUID
    public var order: Int
    public var exerciseID: UUID?
    public var targetSets: Int
    public var repLower: Int
    public var repUpper: Int
    public var restSeconds: Int

    public init(id: UUID, order: Int, exerciseID: UUID?, targetSets: Int, repLower: Int, repUpper: Int, restSeconds: Int) {
        self.id = id
        self.order = order
        self.exerciseID = exerciseID
        self.targetSets = targetSets
        self.repLower = repLower
        self.repUpper = repUpper
        self.restSeconds = restSeconds
    }
}

public struct RunDTO: Codable, Equatable, Sendable {
    public var id: UUID
    public var startedAt: Date
    public var endedAt: Date?
    public var duration: Double
    public var distance: Double
    public var elevationGain: Double
    public var notes: String
    public var route: [LocationSample]

    public init(id: UUID, startedAt: Date, endedAt: Date?, duration: Double, distance: Double, elevationGain: Double, notes: String, route: [LocationSample]) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.duration = duration
        self.distance = distance
        self.elevationGain = elevationGain
        self.notes = notes
        self.route = route
    }
}

public enum BackupError: Error, LocalizedError {
    case unsupportedVersion(Int)

    public var errorDescription: String? {
        switch self {
        case .unsupportedVersion(let v):
            "Dieses Backup (Version \(v)) stammt von einer neueren App-Version."
        }
    }
}

public enum BackupCodec {
    private static let fractional = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
    private static let plain = Date.ISO8601FormatStyle()

    public static func encode(_ file: BackupFile) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(date.formatted(fractional))
        }
        return try encoder.encode(file)
    }

    public static func decode(_ data: Data) throws -> BackupFile {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let text = try container.decode(String.self)
            if let date = try? Date(text, strategy: fractional) { return date }
            if let date = try? Date(text, strategy: plain) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Ungültiges Datum: \(text)")
        }
        let file = try decoder.decode(BackupFile.self, from: data)
        guard file.version <= BackupFile.currentVersion else {
            throw BackupError.unsupportedVersion(file.version)
        }
        return file
    }

    /// CSV aller erledigten Sätze abgeschlossener Trainings. Semikolon und Dezimalkomma,
    /// damit deutsches Excel/Numbers die Datei direkt richtig öffnet.
    public static func csv(_ file: BackupFile, timeZone: TimeZone = .current) -> String {
        let names = Dictionary(file.exercises.map { ($0.id, $0.name) }, uniquingKeysWith: { a, _ in a })
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone

        func field(_ text: String) -> String {
            if text.contains(";") || text.contains("\"") || text.contains("\n") {
                return "\"" + text.replacingOccurrences(of: "\"", with: "\"\"") + "\""
            }
            return text
        }
        func dateString(_ date: Date) -> String {
            let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            return String(format: "%04d-%02d-%02d %02d:%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0, c.hour ?? 0, c.minute ?? 0)
        }

        var lines = ["Datum;Training;Übung;Satz;Satztyp;Gewicht (kg);Wiederholungen;RIR"]
        for workout in file.workouts.sorted(by: { $0.startedAt < $1.startedAt }) where workout.endedAt != nil {
            for entry in workout.entries.sorted(by: { $0.order < $1.order }) {
                let name = entry.exerciseID.flatMap { names[$0] } ?? "Unbekannt"
                let sets = entry.sets.filter(\.isCompleted).sorted { $0.order < $1.order }
                for (index, set) in sets.enumerated() {
                    let kind = SetKind(rawValue: set.kind)?.displayName ?? set.kind
                    lines.append([
                        dateString(workout.startedAt),
                        field(workout.title),
                        field(name),
                        String(index + 1),
                        kind,
                        KgFormat.string(set.weight),
                        String(set.reps),
                        set.rir.map(String.init) ?? "",
                    ].joined(separator: ";"))
                }
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }
}
