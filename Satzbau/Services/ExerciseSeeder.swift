import Foundation
import SwiftData

private struct SeedExercise: Decodable {
    let key: String
    let name: String
    let primary: [String]
    let secondary: [String]
    let equipment: String
    let mechanic: String
    let tracking: String?
    let rest: Int
    let step: Double
    let reps: [Int]
}

/// Legt die mitgelieferten Übungen an. Bereits vorhandene (per `seedKey`) bleiben
/// unangetastet, damit eigene Änderungen erhalten bleiben und neue Übungen aus
/// App-Updates trotzdem dazukommen.
enum ExerciseSeeder {
    @MainActor
    static func seedIfNeeded(context: ModelContext) {
        guard
            let url = Bundle.main.url(forResource: "exercises", withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let seeds = try? JSONDecoder().decode([SeedExercise].self, from: data)
        else {
            assertionFailure("exercises.json fehlt oder ist ungültig")
            return
        }

        let existing = (try? context.fetch(FetchDescriptor<Exercise>())) ?? []
        let knownKeys = Set(existing.compactMap(\.seedKey))

        for seed in seeds where !knownKeys.contains(seed.key) {
            let exercise = Exercise(name: seed.name, isCustom: false)
            exercise.seedKey = seed.key
            exercise.primaryMusclesRaw = seed.primary
            exercise.secondaryMusclesRaw = seed.secondary
            exercise.equipmentRaw = seed.equipment
            exercise.mechanicRaw = seed.mechanic
            exercise.trackingRaw = seed.tracking ?? TrackingType.weightReps.rawValue
            exercise.defaultRestSeconds = seed.rest
            exercise.weightStep = seed.step
            exercise.repRangeLower = seed.reps.first ?? 8
            exercise.repRangeUpper = seed.reps.last ?? 12
            context.insert(exercise)
        }
        try? context.save()
    }
}
