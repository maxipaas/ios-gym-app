import Foundation
import SwiftData
import IronmileCore

struct RestoreSummary {
    var exercises = 0
    var workouts = 0
    var plans = 0
    var runs = 0
    var bodyWeights = 0

    var text: String {
        "\(workouts) Trainings, \(exercises) Übungen, \(plans) Pläne, \(runs) Läufe, \(bodyWeights) Gewichtsmessungen übernommen."
    }
}

/// Wandelt zwischen SwiftData-Modellen und dem Backup-Format aus IronmileCore.
@MainActor
enum BackupService {
    static func makeBackup(from context: ModelContext) throws -> BackupFile {
        let exercises = try context.fetch(FetchDescriptor<Exercise>())
        let workouts = try context.fetch(FetchDescriptor<WorkoutSession>(sortBy: [SortDescriptor(\.startedAt)]))
        let plans = try context.fetch(FetchDescriptor<Plan>())
        let runs = try context.fetch(FetchDescriptor<Run>(sortBy: [SortDescriptor(\.startedAt)]))
        let bodyWeights = try context.fetch(FetchDescriptor<BodyWeightEntry>(sortBy: [SortDescriptor(\.date)]))

        return BackupFile(
            exercises: exercises.map { e in
                ExerciseDTO(
                    id: e.id, seedKey: e.seedKey, name: e.name,
                    primaryMuscles: e.primaryMusclesRaw, secondaryMuscles: e.secondaryMusclesRaw,
                    equipment: e.equipmentRaw, mechanic: e.mechanicRaw, tracking: e.trackingRaw,
                    defaultRestSeconds: e.defaultRestSeconds, weightStep: e.weightStep,
                    repRangeLower: e.repRangeLower, repRangeUpper: e.repRangeUpper,
                    isCustom: e.isCustom, notes: e.notes
                )
            },
            workouts: workouts.map { w in
                WorkoutDTO(
                    id: w.id, title: w.title, startedAt: w.startedAt, endedAt: w.endedAt,
                    notes: w.notes, bodyweight: w.bodyweight, planDayID: w.planDayID,
                    entries: w.sortedEntries.map { entry in
                        EntryDTO(
                            id: entry.id, order: entry.order, exerciseID: entry.exercise?.id,
                            supersetGroup: entry.supersetGroup, notes: entry.notes,
                            sets: entry.sortedSets.map { s in
                                SetDTO(id: s.id, order: s.order, weight: s.weight, reps: s.reps, rir: s.rir,
                                       kind: s.kindRaw, isCompleted: s.isCompleted, completedAt: s.completedAt)
                            },
                            restSeconds: entry.restSeconds,
                            targetRepsLower: entry.targetRepsLower,
                            targetRepsUpper: entry.targetRepsUpper
                        )
                    }
                )
            },
            plans: plans.map { p in
                PlanDTO(
                    id: p.id, name: p.name, notes: p.notes, createdAt: p.createdAt,
                    days: p.sortedDays.map { d in
                        PlanDayDTO(id: d.id, name: d.name, order: d.order, exercises: d.sortedExercises.map { pe in
                            PlanExerciseDTO(id: pe.id, order: pe.order, exerciseID: pe.exercise?.id, targetSets: pe.targetSets,
                                            repLower: pe.repLower, repUpper: pe.repUpper, restSeconds: pe.restSeconds)
                        })
                    }
                )
            },
            runs: runs.map { r in
                let route = r.routeData.flatMap { try? JSONDecoder().decode([LocationSample].self, from: $0) } ?? []
                return RunDTO(id: r.id, startedAt: r.startedAt, endedAt: r.endedAt, duration: r.duration,
                              distance: r.distance, elevationGain: r.elevationGain, notes: r.notes, route: route)
            },
            bodyWeights: bodyWeights.map { BodyWeightDTO(id: $0.id, date: $0.date, weight: $0.weight) }
        )
    }

    /// - Parameter replacing: `true` löscht vorher alle Daten. Sonst werden nur Einträge
    ///   übernommen, deren ID noch nicht existiert (sicheres Zusammenführen).
    static func restore(_ file: BackupFile, into context: ModelContext, replacing: Bool) throws -> RestoreSummary {
        if replacing {
            try deleteAll(in: context)
        }
        var summary = RestoreSummary()

        // Übungen: per ID oder (bei mitgelieferten) per seedKey zuordnen.
        let existing = try context.fetch(FetchDescriptor<Exercise>())
        var byID = Dictionary(existing.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let bySeed = Dictionary(existing.compactMap { e in e.seedKey.map { ($0, e) } }, uniquingKeysWith: { a, _ in a })

        for dto in file.exercises {
            if byID[dto.id] != nil { continue }
            if let key = dto.seedKey, let match = bySeed[key] {
                byID[dto.id] = match
                continue
            }
            let e = Exercise(name: dto.name, isCustom: dto.isCustom)
            e.id = dto.id
            e.seedKey = dto.seedKey
            e.primaryMusclesRaw = dto.primaryMuscles
            e.secondaryMusclesRaw = dto.secondaryMuscles
            e.equipmentRaw = dto.equipment
            e.mechanicRaw = dto.mechanic
            e.trackingRaw = dto.tracking
            e.defaultRestSeconds = dto.defaultRestSeconds
            e.weightStep = dto.weightStep
            e.repRangeLower = dto.repRangeLower
            e.repRangeUpper = dto.repRangeUpper
            e.notes = dto.notes
            context.insert(e)
            byID[dto.id] = e
            summary.exercises += 1
        }

        let workoutIDs = Set(try context.fetch(FetchDescriptor<WorkoutSession>()).map(\.id))
        for dto in file.workouts where !workoutIDs.contains(dto.id) {
            let w = WorkoutSession(title: dto.title, startedAt: dto.startedAt)
            w.id = dto.id
            w.endedAt = dto.endedAt
            w.notes = dto.notes
            w.bodyweight = dto.bodyweight
            w.planDayID = dto.planDayID
            context.insert(w)
            for entryDTO in dto.entries {
                let entry = ExerciseEntry(order: entryDTO.order)
                entry.id = entryDTO.id
                entry.supersetGroup = entryDTO.supersetGroup
                entry.notes = entryDTO.notes
                entry.restSeconds = entryDTO.restSeconds
                entry.targetRepsLower = entryDTO.targetRepsLower
                entry.targetRepsUpper = entryDTO.targetRepsUpper
                context.insert(entry)
                entry.session = w
                entry.exercise = entryDTO.exerciseID.flatMap { byID[$0] }
                for setDTO in entryDTO.sets {
                    let s = SetEntry(order: setDTO.order, weight: setDTO.weight, reps: setDTO.reps)
                    s.id = setDTO.id
                    s.rir = setDTO.rir
                    s.kindRaw = setDTO.kind
                    s.isCompleted = setDTO.isCompleted
                    s.completedAt = setDTO.completedAt
                    context.insert(s)
                    s.entry = entry
                }
            }
            summary.workouts += 1
        }

        let planIDs = Set(try context.fetch(FetchDescriptor<Plan>()).map(\.id))
        for dto in file.plans where !planIDs.contains(dto.id) {
            let p = Plan(name: dto.name)
            p.id = dto.id
            p.notes = dto.notes
            p.createdAt = dto.createdAt
            context.insert(p)
            for dayDTO in dto.days {
                let d = PlanDay(name: dayDTO.name, order: dayDTO.order)
                d.id = dayDTO.id
                context.insert(d)
                d.plan = p
                for peDTO in dayDTO.exercises {
                    let pe = PlanExercise(order: peDTO.order)
                    pe.id = peDTO.id
                    pe.targetSets = peDTO.targetSets
                    pe.repLower = peDTO.repLower
                    pe.repUpper = peDTO.repUpper
                    pe.restSeconds = peDTO.restSeconds
                    context.insert(pe)
                    pe.day = d
                    pe.exercise = peDTO.exerciseID.flatMap { byID[$0] }
                }
            }
            summary.plans += 1
        }

        let runIDs = Set(try context.fetch(FetchDescriptor<Run>()).map(\.id))
        for dto in file.runs where !runIDs.contains(dto.id) {
            let r = Run(startedAt: dto.startedAt)
            r.id = dto.id
            r.endedAt = dto.endedAt
            r.duration = dto.duration
            r.distance = dto.distance
            r.elevationGain = dto.elevationGain
            r.notes = dto.notes
            r.routeData = dto.route.isEmpty ? nil : try JSONEncoder().encode(dto.route)
            context.insert(r)
            summary.runs += 1
        }

        let weightIDs = Set(try context.fetch(FetchDescriptor<BodyWeightEntry>()).map(\.id))
        for dto in file.bodyWeights where !weightIDs.contains(dto.id) {
            let entry = BodyWeightEntry(date: dto.date, weight: dto.weight)
            entry.id = dto.id
            context.insert(entry)
            summary.bodyWeights += 1
        }

        try context.save()
        return summary
    }

    private static func deleteAll(in context: ModelContext) throws {
        for w in try context.fetch(FetchDescriptor<WorkoutSession>()) { context.delete(w) }
        for p in try context.fetch(FetchDescriptor<Plan>()) { context.delete(p) }
        for r in try context.fetch(FetchDescriptor<Run>()) { context.delete(r) }
        for b in try context.fetch(FetchDescriptor<BodyWeightEntry>()) { context.delete(b) }
        for e in try context.fetch(FetchDescriptor<Exercise>()) { context.delete(e) }
        try context.save()
    }
}
