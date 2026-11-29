import Foundation
import SwiftData
import IronmileCore

/// Alle Änderungen an Trainings laufen hierüber, damit die Views schlank bleiben.
@MainActor
enum WorkoutService {
    static func startEmpty(in context: ModelContext) -> WorkoutSession {
        let session = WorkoutSession(title: defaultTitle(for: Date()))
        context.insert(session)
        try? context.save()
        return session
    }

    /// Neues Training mit denselben Übungen und Sätzen (Gewichte und Wdh. vorbefüllt).
    static func repeatWorkout(_ template: WorkoutSession, in context: ModelContext) -> WorkoutSession {
        let session = WorkoutSession(title: template.title)
        context.insert(session)
        for (index, oldEntry) in template.sortedEntries.enumerated() {
            guard let exercise = oldEntry.exercise else { continue }
            let entry = ExerciseEntry(order: index)
            context.insert(entry)
            entry.session = session
            entry.exercise = exercise
            entry.supersetGroup = oldEntry.supersetGroup
            for (setIndex, oldSet) in oldEntry.sortedSets.enumerated() where oldSet.isCompleted {
                let set = SetEntry(order: setIndex, weight: oldSet.weight, reps: oldSet.reps, kind: oldSet.kind)
                context.insert(set)
                set.entry = entry
            }
            if (entry.sets ?? []).isEmpty { addSet(to: entry, in: context) }
        }
        try? context.save()
        return session
    }

    /// Fügt Übungen hinzu und befüllt die Sätze mit den Werten vom letzten Mal.
    static func add(_ exercises: [Exercise], to session: WorkoutSession, in context: ModelContext) {
        var order = session.nextEntryOrder
        for exercise in exercises {
            let entry = ExerciseEntry(order: order)
            order += 1
            context.insert(entry)
            entry.session = session
            entry.exercise = exercise

            let previous = lastCompletedSets(for: exercise, excluding: session)
            if previous.isEmpty {
                for i in 0..<3 {
                    let set = SetEntry(order: i)
                    context.insert(set)
                    set.entry = entry
                }
            } else {
                for (i, old) in previous.enumerated() {
                    let set = SetEntry(order: i, weight: old.weight, reps: old.reps, kind: old.kind)
                    context.insert(set)
                    set.entry = entry
                }
            }
        }
        try? context.save()
    }

    /// Startet ein Training aus einem Plan-Tag: Übungen mit Zielsätzen, Pause und
    /// Wiederholungsziel, Gewichte und Wdh. vom letzten Mal.
    static func start(from day: PlanDay, in context: ModelContext) -> WorkoutSession {
        let session = WorkoutSession(title: day.name.isEmpty ? defaultTitle(for: Date()) : day.name)
        session.planDayID = day.id
        context.insert(session)

        for (index, planned) in day.sortedExercises.enumerated() {
            guard let exercise = planned.exercise else { continue }
            let entry = ExerciseEntry(order: index)
            context.insert(entry)
            entry.session = session
            entry.exercise = exercise
            entry.restSeconds = planned.restSeconds
            entry.targetRepsLower = planned.repLower
            entry.targetRepsUpper = planned.repUpper

            let previous = lastCompletedSets(for: exercise, excluding: session).filter { $0.kind != .warmup }
            for setIndex in 0..<max(1, planned.targetSets) {
                let old = setIndex < previous.count ? previous[setIndex] : previous.last
                let set = SetEntry(
                    order: setIndex,
                    weight: old?.weight ?? 0,
                    reps: old?.reps ?? planned.repLower
                )
                context.insert(set)
                set.entry = entry
            }
        }
        try? context.save()
        return session
    }

    /// Aufwärmrampe vor den ersten Arbeitssatz setzen (Stange, 40/60/80 %).
    static func addWarmups(to entry: ExerciseEntry, bar: Double, in context: ModelContext) {
        guard canAddWarmups(to: entry, bar: bar) else { return }
        let workingWeight = entry.sortedSets.first { $0.kind != .warmup }?.weight ?? 0
        let ramp = WarmupCalculator.ramp(workingWeight: workingWeight, bar: bar)
        for set in entry.sortedSets {
            set.order += ramp.count
        }
        for (index, warmup) in ramp.enumerated() {
            let set = SetEntry(order: index, weight: warmup.weight, reps: warmup.reps, kind: .warmup)
            context.insert(set)
            set.entry = entry
        }
    }

    static func canAddWarmups(to entry: ExerciseEntry, bar: Double) -> Bool {
        let sets = entry.sortedSets
        guard !sets.contains(where: { $0.kind == .warmup }),
              let working = sets.first(where: { $0.kind != .warmup })
        else { return false }
        return working.weight > bar
    }

    /// Neuer Satz übernimmt Gewicht und Wdh. des vorherigen.
    @discardableResult
    static func addSet(to entry: ExerciseEntry, in context: ModelContext) -> SetEntry {
        let last = entry.sortedSets.last
        let set = SetEntry(
            order: entry.nextSetOrder,
            weight: last?.weight ?? 0,
            reps: last?.reps ?? 0,
            kind: last?.kind == .warmup ? .working : (last?.kind ?? .working)
        )
        context.insert(set)
        set.entry = entry
        return set
    }

    static func delete(_ set: SetEntry, in context: ModelContext) {
        set.entry?.sets?.removeAll { $0.id == set.id }
        context.delete(set)
    }

    static func delete(_ entry: ExerciseEntry, in context: ModelContext) {
        entry.session?.entries?.removeAll { $0.id == entry.id }
        context.delete(entry)
    }

    static func toggleCompleted(_ set: SetEntry) {
        set.isCompleted.toggle()
        set.completedAt = set.isCompleted ? Date() : nil
    }

    /// Verschiebt eine Übung um eine Position nach oben (-1) oder unten (+1).
    static func move(_ entry: ExerciseEntry, by offset: Int) {
        guard let session = entry.session else { return }
        var entries = session.sortedEntries
        guard let index = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        let target = index + offset
        guard entries.indices.contains(target) else { return }
        entries.swapAt(index, target)
        for (i, e) in entries.enumerated() { e.order = i }
    }

    /// Verbindet eine Übung mit der nächsten zu einem Supersatz bzw. löst ihn.
    static func toggleSupersetWithNext(_ entry: ExerciseEntry) {
        guard let session = entry.session else { return }
        let entries = session.sortedEntries
        guard let index = entries.firstIndex(where: { $0.id == entry.id }), index + 1 < entries.count else { return }
        let next = entries[index + 1]
        if let group = entry.supersetGroup, group == next.supersetGroup {
            next.supersetGroup = nil
            if index == 0 || entries[index - 1].supersetGroup != group { entry.supersetGroup = nil }
        } else {
            let group = entry.supersetGroup ?? ((entries.compactMap(\.supersetGroup).max() ?? 0) + 1)
            entry.supersetGroup = group
            next.supersetGroup = group
        }
    }

    /// Beendet das Training. Nicht abgehakte Sätze und leere Übungen werden entfernt.
    static func finish(_ session: WorkoutSession, in context: ModelContext) {
        removeOpenSets(in: session, context: context)
        session.endedAt = Date()
        try? context.save()
    }

    static func removeOpenSets(in session: WorkoutSession, context: ModelContext) {
        for entry in session.sortedEntries {
            for set in entry.sortedSets where !set.isCompleted {
                delete(set, in: context)
            }
            if (entry.sets ?? []).isEmpty {
                delete(entry, in: context)
            }
        }
        try? context.save()
    }

    static func discard(_ session: WorkoutSession, in context: ModelContext) {
        context.delete(session)
        try? context.save()
    }

    /// Löscht erst, nachdem die Ansicht geschlossen ist. Sonst kann SwiftUI während
    /// der Animation noch auf das gelöschte Objekt zugreifen und abstürzen.
    static func discardAfterDismiss(_ session: WorkoutSession, in context: ModelContext) {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(600))
            discard(session, in: context)
        }
    }

    static func openSetCount(in session: WorkoutSession) -> Int {
        session.sortedEntries.flatMap(\.sortedSets).filter { !$0.isCompleted }.count
    }

    // MARK: - Verlauf

    /// Abgehakte Sätze aus dem letzten abgeschlossenen Training mit dieser Übung.
    static func lastCompletedSets(for exercise: Exercise, excluding session: WorkoutSession?) -> [SetEntry] {
        let candidates = (exercise.entries ?? []).filter { entry in
            guard let s = entry.session, s.isFinished else { return false }
            return s.id != session?.id && entry.sortedSets.contains(where: \.isCompleted)
        }
        guard let latest = candidates.max(by: { ($0.session?.startedAt ?? .distantPast) < ($1.session?.startedAt ?? .distantPast) }) else {
            return []
        }
        return latest.sortedSets.filter(\.isCompleted)
    }

    /// Alle abgeschlossenen Trainings einer Übung, chronologisch.
    static func history(for exercise: Exercise) -> [SessionSample] {
        (exercise.entries ?? [])
            .filter { $0.session?.isFinished == true }
            .compactMap(\.sample)
            .sorted { $0.date < $1.date }
    }

    /// Abgehakte Sätze aus allen anderen abgeschlossenen Trainings, Grundlage für Rekorde.
    static func previousSets(for exercise: Exercise, excluding session: WorkoutSession) -> [SetSample] {
        (exercise.entries ?? [])
            .filter { $0.session?.isFinished == true && $0.session?.id != session.id }
            .flatMap { $0.sortedSets.filter(\.isCompleted).map(\.sample) }
    }

    static func defaultTitle(for date: Date) -> String {
        let hour = Calendar.current.component(.hour, from: date)
        switch hour {
        case 5..<11: return "Morgentraining"
        case 11..<14: return "Mittagstraining"
        case 14..<18: return "Nachmittagstraining"
        default: return "Abendtraining"
        }
    }
}
