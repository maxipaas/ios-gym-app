import Foundation
import SwiftData

struct PlanTemplate: Identifiable {
    struct Day {
        let name: String
        let exercises: [(key: String, sets: Int)]
    }

    let id: String
    let name: String
    let summary: String
    let days: [Day]

    static let all: [PlanTemplate] = [
        PlanTemplate(
            id: "ppl", name: "Push / Pull / Beine",
            summary: "3 Tage, ideal für 3–6 Trainings pro Woche",
            days: [
                Day(name: "Push", exercises: [
                    ("bench_press", 3), ("db_incline_press", 3), ("db_shoulder_press", 3),
                    ("lateral_raise", 3), ("triceps_pushdown", 3),
                ]),
                Day(name: "Pull", exercises: [
                    ("lat_pulldown", 3), ("barbell_row", 3), ("cable_row", 3),
                    ("face_pull", 3), ("db_curl", 3),
                ]),
                Day(name: "Beine", exercises: [
                    ("squat", 3), ("romanian_deadlift", 3), ("leg_press", 3),
                    ("lying_leg_curl", 3), ("standing_calf_raise", 3),
                ]),
            ]
        ),
        PlanTemplate(
            id: "upper-lower", name: "Oberkörper / Unterkörper",
            summary: "2 Tage im Wechsel, ideal für 4 Trainings pro Woche",
            days: [
                Day(name: "Oberkörper", exercises: [
                    ("bench_press", 3), ("barbell_row", 3), ("overhead_press", 3),
                    ("lat_pulldown", 3), ("ez_curl", 2), ("triceps_pushdown", 2),
                ]),
                Day(name: "Unterkörper", exercises: [
                    ("squat", 3), ("romanian_deadlift", 3), ("leg_press", 3),
                    ("seated_leg_curl", 3), ("standing_calf_raise", 3), ("cable_crunch", 3),
                ]),
            ]
        ),
        PlanTemplate(
            id: "full-body", name: "Ganzkörper A / B",
            summary: "2 Tage im Wechsel, ideal für 2–3 Trainings pro Woche",
            days: [
                Day(name: "Ganzkörper A", exercises: [
                    ("squat", 3), ("bench_press", 3), ("barbell_row", 3),
                    ("lateral_raise", 2), ("plank", 2),
                ]),
                Day(name: "Ganzkörper B", exercises: [
                    ("deadlift", 3), ("overhead_press", 3), ("lat_pulldown", 3),
                    ("bulgarian_split_squat", 2), ("hanging_leg_raise", 2),
                ]),
            ]
        ),
    ]
}

@MainActor
enum PlanService {
    static func create(from template: PlanTemplate, in context: ModelContext) -> Plan {
        let exercises = (try? context.fetch(FetchDescriptor<Exercise>())) ?? []
        let byKey = Dictionary(exercises.compactMap { e in e.seedKey.map { ($0, e) } }, uniquingKeysWith: { a, _ in a })

        let plan = Plan(name: template.name)
        context.insert(plan)
        for (dayIndex, templateDay) in template.days.enumerated() {
            let day = PlanDay(name: templateDay.name, order: dayIndex)
            context.insert(day)
            day.plan = plan
            for (order, item) in templateDay.exercises.enumerated() {
                guard let exercise = byKey[item.key] else { continue }
                add(exercise, sets: item.sets, to: day, order: order, in: context)
            }
        }
        try? context.save()
        return plan
    }

    static func createEmpty(in context: ModelContext) -> Plan {
        let plan = Plan(name: "Neuer Plan")
        context.insert(plan)
        let day = PlanDay(name: "Tag A", order: 0)
        context.insert(day)
        day.plan = plan
        try? context.save()
        return plan
    }

    static func addDay(to plan: Plan, in context: ModelContext) {
        let order = ((plan.days ?? []).map(\.order).max() ?? -1) + 1
        let letter = Character(UnicodeScalar(UInt8(65 + min(order, 25))))
        let day = PlanDay(name: "Tag \(letter)", order: order)
        context.insert(day)
        day.plan = plan
    }

    static func add(_ exercises: [Exercise], to day: PlanDay, in context: ModelContext) {
        var order = ((day.exercises ?? []).map(\.order).max() ?? -1) + 1
        for exercise in exercises {
            add(exercise, sets: 3, to: day, order: order, in: context)
            order += 1
        }
    }

    private static func add(_ exercise: Exercise, sets: Int, to day: PlanDay, order: Int, in context: ModelContext) {
        let planned = PlanExercise(order: order)
        planned.targetSets = sets
        planned.repLower = exercise.repRangeLower
        planned.repUpper = exercise.repRangeUpper
        planned.restSeconds = exercise.defaultRestSeconds
        context.insert(planned)
        planned.day = day
        planned.exercise = exercise
    }

    static func delete(_ planned: PlanExercise, in context: ModelContext) {
        planned.day?.exercises?.removeAll { $0.id == planned.id }
        context.delete(planned)
    }

    static func delete(_ day: PlanDay, in context: ModelContext) {
        day.plan?.days?.removeAll { $0.id == day.id }
        context.delete(day)
    }

    static func move(_ day: PlanDay, by offset: Int) {
        guard let plan = day.plan else { return }
        var days = plan.sortedDays
        guard let index = days.firstIndex(where: { $0.id == day.id }), days.indices.contains(index + offset) else { return }
        days.swapAt(index, index + offset)
        for (i, d) in days.enumerated() { d.order = i }
    }

    static func moveExercises(in day: PlanDay, from source: IndexSet, to destination: Int) {
        var items = day.sortedExercises
        items.move(fromOffsets: source, toOffset: destination)
        for (i, item) in items.enumerated() { item.order = i }
    }

    /// Der Tag nach dem zuletzt trainierten Tag dieses Plans (zyklisch).
    static func nextDay(in plan: Plan, sessions: [WorkoutSession]) -> PlanDay? {
        let days = plan.sortedDays
        guard !days.isEmpty else { return nil }
        let ids = Set(days.map(\.id))
        let last = sessions
            .filter { $0.isFinished && $0.planDayID.map(ids.contains) == true }
            .max { $0.startedAt < $1.startedAt }
        guard let lastID = last?.planDayID, let index = days.firstIndex(where: { $0.id == lastID }) else {
            return days.first
        }
        return days[(index + 1) % days.count]
    }

    /// Plan, aus dem zuletzt trainiert wurde, sonst der neueste.
    static func currentPlan(_ plans: [Plan], sessions: [WorkoutSession]) -> Plan? {
        let dayToPlan = Dictionary(
            plans.flatMap { plan in (plan.days ?? []).map { ($0.id, plan) } },
            uniquingKeysWith: { a, _ in a }
        )
        let recent = sessions
            .filter { $0.isFinished }
            .sorted { $0.startedAt > $1.startedAt }
            .lazy
            .compactMap { $0.planDayID.flatMap { dayToPlan[$0] } }
            .first
        return recent ?? plans.max { $0.createdAt < $1.createdAt }
    }
}
