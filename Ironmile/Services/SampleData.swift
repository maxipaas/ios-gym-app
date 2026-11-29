#if DEBUG
import Foundation
import SwiftData
import IronmileCore

/// Erzeugt 26 Wochen Beispieltrainings (Push/Pull/Beine mit Progression) und Läufe.
/// Nur im Debug-Build und nur mit Startparameter `-sampleData` bei leerer Datenbank,
/// damit echte Daten nie vermischt werden.
@MainActor
enum SampleData {
    static func insertIfRequested(context: ModelContext) {
        guard ProcessInfo.processInfo.arguments.contains("-sampleData") else { return }
        let count = (try? context.fetchCount(FetchDescriptor<WorkoutSession>())) ?? 0
        guard count == 0 else { return }
        insert(into: context)
    }

    private struct Template {
        let title: String
        let exercises: [(key: String, from: Double, to: Double)]
    }

    private static let plans = [
        Template(title: "Push", exercises: [
            ("bench_press", 60, 82.5), ("db_shoulder_press", 16, 24),
            ("triceps_pushdown", 20, 32.5), ("lateral_raise", 8, 12),
        ]),
        Template(title: "Pull", exercises: [
            ("barbell_row", 50, 72.5), ("lat_pulldown", 45, 65),
            ("face_pull", 15, 22.5), ("db_curl", 10, 16),
        ]),
        Template(title: "Beine", exercises: [
            ("squat", 70, 105), ("romanian_deadlift", 60, 95),
            ("leg_extension", 35, 55), ("standing_calf_raise", 60, 90),
        ]),
    ]

    static func insert(into context: ModelContext, weeks: Int = 26) {
        let calendar = Calendar.current
        let exercises = (try? context.fetch(FetchDescriptor<Exercise>())) ?? []
        let byKey = Dictionary(exercises.compactMap { e in e.seedKey.map { ($0, e) } }, uniquingKeysWith: { a, _ in a })
        guard let thisWeek = calendar.dateInterval(of: .weekOfYear, for: Date())?.start else { return }

        var random = SeededRandom(seed: 42)
        let now = Date()
        var planIndex = 0

        for week in 0..<weeks {
            guard let weekStart = calendar.date(byAdding: .day, value: -7 * (weeks - 1 - week), to: thisWeek) else { continue }
            let progress = Double(week) / Double(max(weeks - 1, 1))

            // Krafttraining Mo/Mi/Fr, gelegentlich ausgelassen
            for offset in [0, 2, 4] where random.next() > 0.15 {
                guard let day = calendar.date(byAdding: .day, value: offset, to: weekStart),
                      let start = calendar.date(bySettingHour: 18, minute: Int(random.next() * 40), second: 0, of: day),
                      start < now
                else { continue }
                let plan = plans[planIndex % plans.count]
                planIndex += 1
                let session = WorkoutSession(title: plan.title, startedAt: start)
                session.endedAt = start.addingTimeInterval(3000 + random.next() * 1500)
                context.insert(session)

                for (order, item) in plan.exercises.enumerated() {
                    guard let exercise = byKey[item.key] else { continue }
                    let entry = ExerciseEntry(order: order)
                    context.insert(entry)
                    entry.session = session
                    entry.exercise = exercise
                    let noise = (random.next() - 0.5) * 0.06
                    let weight = roundToStep(item.from + (item.to - item.from) * min(1, progress + noise), step: exercise.weightStep)
                    for setIndex in 0..<3 {
                        let reps = exercise.repRangeLower + Int(random.next() * Double(exercise.repRangeUpper - exercise.repRangeLower + 1)) - setIndex / 2
                        let set = SetEntry(order: setIndex, weight: weight, reps: max(1, reps))
                        set.isCompleted = true
                        set.completedAt = start.addingTimeInterval(Double(order * 600 + setIndex * 150))
                        context.insert(set)
                        set.entry = entry
                    }
                }
            }

            // Läufe Di und Sa
            for offset in [1, 5] where random.next() > 0.3 {
                guard let day = calendar.date(byAdding: .day, value: offset, to: weekStart),
                      let start = calendar.date(bySettingHour: 7, minute: 30, second: 0, of: day),
                      start < now
                else { continue }
                let km = 3 + random.next() * 7
                let pace = 330 - progress * 30 + (random.next() - 0.5) * 20
                let route = loop(meters: km * 1000, pace: pace, start: start, random: &random)
                let track = RunMath.track(from: route)
                let run = Run(startedAt: start)
                run.distance = track.last?.distance ?? km * 1000
                run.duration = track.last?.elapsed ?? km * pace
                run.endedAt = start.addingTimeInterval(run.duration)
                run.elevationGain = RunMath.elevationGain(route.compactMap(\.altitude))
                run.routeData = try? JSONEncoder().encode(route)
                context.insert(run)
            }
        }

        // Körpergewicht: alle 1–3 Tage morgens, langsam von 84 auf 80,5 kg mit Tagesschwankung
        let firstDay = calendar.date(byAdding: .day, value: -7 * (weeks - 1), to: thisWeek) ?? thisWeek
        var dayOffset = 0
        while let date = calendar.date(byAdding: .day, value: dayOffset, to: firstDay),
              let morning = calendar.date(bySettingHour: 7, minute: 10, second: 0, of: date),
              morning < now {
            let progress = Double(dayOffset) / Double(weeks * 7)
            let weight = 84 - 3.5 * progress + (random.next() - 0.5) * 1.2
            context.insert(BodyWeightEntry(date: morning, weight: (weight * 10).rounded() / 10))
            dayOffset += 1 + Int(random.next() * 2.5)
        }
        try? context.save()
    }
}

extension SampleData {
    /// Rundkurs im Tiergarten mit leicht schwankendem Tempo, ein Punkt alle 20 m.
    fileprivate static func loop(meters: Double, pace: Double, start: Date, random: inout SeededRandom) -> [LocationSample] {
        let center = (lat: 52.5145, lon: 13.3501)
        let radius = meters / (2 * .pi) / 1.05
        let count = Int(meters / 20)
        let phase = random.next() * 2 * .pi
        var time = start
        var result: [LocationSample] = []
        for i in 0...count {
            let theta = Double(i) / Double(count) * 2 * .pi
            let r = radius * (1 + 0.22 * sin(3 * theta + phase))
            let lat = center.lat + r * cos(theta) / 111_195
            let lon = center.lon + r * sin(theta) / (111_195 * cos(center.lat * .pi / 180))
            let altitude = 35 + 6 * sin(2 * theta + phase)
            if i > 0 {
                let local = pace * (1 + 0.06 * sin(theta * 4 + phase) + (random.next() - 0.5) * 0.04)
                time = time.addingTimeInterval(20 / 1000 * local)
            }
            result.append(LocationSample(latitude: lat, longitude: lon, altitude: altitude, timestamp: time))
        }
        return result
    }
}

/// Deterministischer Zufall, damit die Beispieldaten immer gleich aussehen.
private struct SeededRandom {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    /// Zahl in 0..<1
    mutating func next() -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Double(state >> 11) / Double(1 << 53)
    }
}
#endif
