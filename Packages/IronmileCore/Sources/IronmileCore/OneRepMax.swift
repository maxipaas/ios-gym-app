import Foundation

/// Geschätztes Ein-Wiederholungs-Maximum (e1RM) nach Epley.
public enum OneRepMax {
    /// Über 12 Wiederholungen wird die Schätzung zu ungenau.
    public static let maxRepsForEstimate = 12

    public static func epley(weight: Double, reps: Int) -> Double? {
        guard weight > 0, reps > 0, reps <= maxRepsForEstimate else { return nil }
        if reps == 1 { return weight }
        return weight * (1 + Double(reps) / 30)
    }

    public static func estimate(_ set: SetSample) -> Double? {
        guard set.isWorking else { return nil }
        return epley(weight: set.weight, reps: set.reps)
    }

    /// Bestes e1RM einer Satzliste (nur Arbeitssätze).
    public static func best(of sets: [SetSample]) -> Double? {
        sets.compactMap(estimate).max()
    }

    /// Bestes e1RM pro Training, chronologisch.
    public static func sessionBests(_ sessions: [SessionSample]) -> [DatedValue] {
        sessions
            .sorted { $0.date < $1.date }
            .compactMap { session in
                best(of: session.sets).map { DatedValue(date: session.date, value: $0) }
            }
    }

    /// Umkehrung: welches Gewicht schafft man bei gegebenem 1RM für `reps` Wiederholungen?
    public static func weight(forReps reps: Int, oneRepMax: Double) -> Double {
        guard reps > 1 else { return oneRepMax }
        return oneRepMax / (1 + Double(reps) / 30)
    }
}
