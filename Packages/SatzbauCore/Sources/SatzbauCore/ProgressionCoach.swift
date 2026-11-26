import Foundation

public struct RepRange: Hashable, Codable, Sendable {
    public var lower: Int
    public var upper: Int

    public init(lower: Int, upper: Int) {
        self.lower = min(lower, upper)
        self.upper = max(lower, upper)
    }

    public static let strength = RepRange(lower: 5, upper: 8)
    public static let hypertrophy = RepRange(lower: 8, upper: 12)
    public static let isolation = RepRange(lower: 10, upper: 15)
}

public enum CoachAction: String, Sendable {
    case increase
    case hold
    case deload
    case returnFromDeload
}

public struct CoachSuggestion: Hashable, Sendable {
    public var action: CoachAction
    public var weight: Double
    public var targetReps: Int
    public var sets: Int
    public var message: String
}

/// Doppelte Progression: erst Wiederholungen bis zum oberen Ende des Bereichs steigern,
/// dann Gewicht erhöhen. Erkennt Stagnation und schlägt einen Deload vor.
public enum ProgressionCoach {
    public static let stagnationSessions = 3
    public static let deloadFactor = 0.9
    /// Ein Gewichtsabfall um mindestens 8 % gegenüber dem Vortraining gilt als Deload.
    public static let deloadDetectionFactor = 0.92

    /// - Parameter history: Trainings dieser Übung, beliebige Reihenfolge.
    public static func suggest(history: [SessionSample], repRange: RepRange, increment: Double) -> CoachSuggestion? {
        let sessions = history
            .filter { !$0.workingSets.isEmpty }
            .sorted { $0.date < $1.date }
        guard let last = sessions.last else { return nil }

        let working = last.workingSets
        let top = working.map(\.weight).max() ?? 0
        let topSets = working.filter { abs($0.weight - top) < 0.001 }
        let setCount = max(working.count, 1)
        let minTopReps = topSets.map(\.reps).min() ?? 0

        // Körpergewicht: nur Wiederholungen steigern.
        if top <= 0 {
            let target = minTopReps + 1
            return CoachSuggestion(
                action: .hold, weight: 0, targetReps: target, sets: setCount,
                message: "Ziel: \(target) Wdh. pro Satz"
            )
        }

        let tops = sessions.map { $0.workingSets.map(\.weight).max() ?? 0 }

        // Letztes Training war ein Deload → zurück aufs vorherige Arbeitsgewicht.
        if tops.count >= 2, top <= tops[tops.count - 2] * deloadDetectionFactor {
            let previousTop = tops[tops.count - 2]
            return CoachSuggestion(
                action: .returnFromDeload, weight: previousTop, targetReps: repRange.lower, sets: setCount,
                message: "Nach dem Deload zurück auf \(KgFormat.string(previousTop)) kg"
            )
        }

        if isStagnating(sessions: sessions, tops: tops) {
            let weight = max(roundToStep(top * deloadFactor, step: max(increment, 0.5)), 0)
            return CoachSuggestion(
                action: .deload, weight: weight, targetReps: repRange.lower, sets: setCount,
                message: "Seit \(stagnationSessions) Trainings kein Fortschritt. Deload mit \(KgFormat.string(weight)) kg, dann neu angreifen"
            )
        }

        let allHitTop = topSets.allSatisfy { set in
            set.reps >= repRange.upper && (set.rir.map { $0 >= 1 } ?? true)
        }
        if allHitTop {
            let weight = top + increment
            return CoachSuggestion(
                action: .increase, weight: weight, targetReps: repRange.lower, sets: setCount,
                message: "Alle Sätze mit \(repRange.upper) Wdh. geschafft: \(KgFormat.string(weight)) kg"
            )
        }

        let target = min(repRange.upper, max(repRange.lower, minTopReps + 1))
        return CoachSuggestion(
            action: .hold, weight: top, targetReps: target, sets: setCount,
            message: "Bei \(KgFormat.string(top)) kg bleiben, Ziel: \(target) Wdh. pro Satz"
        )
    }

    /// Stagnation: Das beste e1RM der letzten 3 Trainings liegt nicht über dem besten davor.
    /// Trainings nach einem Deload werden nicht mitgezählt, sonst würde dauernd Deload empfohlen.
    static func isStagnating(sessions: [SessionSample], tops: [Double]) -> Bool {
        guard sessions.count >= stagnationSessions + 1 else { return false }
        let recentRange = (sessions.count - stagnationSessions)..<sessions.count
        for i in recentRange where i > 0 && tops[i] <= tops[i - 1] * deloadDetectionFactor {
            return false
        }
        let bests = sessions.map { OneRepMax.best(of: $0.sets) ?? 0 }
        let recentBest = bests[recentRange].max() ?? 0
        let earlierBest = bests[..<recentRange.lowerBound].max() ?? 0
        return earlierBest > 0 && recentBest <= earlierBest
    }
}
