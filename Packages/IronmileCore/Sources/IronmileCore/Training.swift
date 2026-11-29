import Foundation

/// Art eines Satzes. Aufwärmsätze zählen nicht für Volumen, Rekorde oder Progression.
public enum SetKind: String, Codable, CaseIterable, Sendable, Identifiable {
    case warmup
    case working
    case drop
    case failure

    public var id: String { rawValue }

    public var countsAsWorking: Bool { self != .warmup }

    public var displayName: String {
        switch self {
        case .warmup: "Aufwärmsatz"
        case .working: "Arbeitssatz"
        case .drop: "Dropsatz"
        case .failure: "Bis Versagen"
        }
    }

    /// Kürzel für die Satz-Spalte. Arbeitssätze zeigen stattdessen ihre Nummer.
    public var shortLabel: String {
        switch self {
        case .warmup: "A"
        case .working: ""
        case .drop: "D"
        case .failure: "V"
        }
    }
}

/// Ein einzelner Satz, unabhängig von der Speicherung.
public struct SetSample: Hashable, Sendable {
    public var weight: Double
    public var reps: Int
    public var kind: SetKind
    /// Reps in Reserve (0 = bis Versagen), optional.
    public var rir: Int?

    public init(weight: Double, reps: Int, kind: SetKind = .working, rir: Int? = nil) {
        self.weight = weight
        self.reps = reps
        self.kind = kind
        self.rir = rir
    }

    public var isWorking: Bool { kind.countsAsWorking && reps > 0 }
    public var volume: Double { weight * Double(reps) }
}

/// Alle Sätze einer Übung in einem Training.
public struct SessionSample: Hashable, Sendable {
    public var date: Date
    public var sets: [SetSample]

    public init(date: Date, sets: [SetSample]) {
        self.date = date
        self.sets = sets
    }

    public var workingSets: [SetSample] { sets.filter(\.isWorking) }
}

/// Ein Wert zu einem Zeitpunkt (z. B. bestes e1RM eines Trainings).
public struct DatedValue: Hashable, Sendable {
    public var date: Date
    public var value: Double

    public init(date: Date, value: Double) {
        self.date = date
        self.value = value
    }
}

/// Rundet auf die nächste Gewichtsstufe (z. B. 2,5 kg).
public func roundToStep(_ value: Double, step: Double) -> Double {
    guard step > 0 else { return value }
    return (value / step).rounded() * step
}
