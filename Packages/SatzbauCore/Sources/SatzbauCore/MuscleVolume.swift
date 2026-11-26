import Foundation

public enum MuscleFamily: String, CaseIterable, Sendable, Identifiable {
    case chest, back, shoulders, arms, core, legs

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .chest: "Brust"
        case .back: "Rücken"
        case .shoulders: "Schultern"
        case .arms: "Arme"
        case .core: "Rumpf"
        case .legs: "Beine"
        }
    }
}

public enum MuscleGroup: String, Codable, CaseIterable, Sendable, Identifiable {
    case chest
    case frontDelts, sideDelts, rearDelts
    case lats, upperBack, traps, lowerBack
    case biceps, triceps, forearms
    case abs, obliques
    case glutes, quads, hamstrings, adductors, abductors, calves

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .chest: "Brust"
        case .frontDelts: "Vordere Schulter"
        case .sideDelts: "Seitliche Schulter"
        case .rearDelts: "Hintere Schulter"
        case .lats: "Latissimus"
        case .upperBack: "Oberer Rücken"
        case .traps: "Nacken"
        case .lowerBack: "Unterer Rücken"
        case .biceps: "Bizeps"
        case .triceps: "Trizeps"
        case .forearms: "Unterarme"
        case .abs: "Bauch"
        case .obliques: "Seitlicher Bauch"
        case .glutes: "Gesäß"
        case .quads: "Oberschenkel vorne"
        case .hamstrings: "Oberschenkel hinten"
        case .adductors: "Adduktoren"
        case .abductors: "Abduktoren"
        case .calves: "Waden"
        }
    }

    public var family: MuscleFamily {
        switch self {
        case .chest: .chest
        case .frontDelts, .sideDelts, .rearDelts: .shoulders
        case .lats, .upperBack, .traps, .lowerBack: .back
        case .biceps, .triceps, .forearms: .arms
        case .abs, .obliques: .core
        case .glutes, .quads, .hamstrings, .adductors, .abductors, .calves: .legs
        }
    }
}

/// Arbeit an Muskeln aus einem Übungseintrag.
public struct MuscleWork: Sendable {
    public var primary: [MuscleGroup]
    public var secondary: [MuscleGroup]
    public var workingSets: Int
    public var date: Date

    public init(primary: [MuscleGroup], secondary: [MuscleGroup], workingSets: Int, date: Date) {
        self.primary = primary
        self.secondary = secondary
        self.workingSets = workingSets
        self.date = date
    }
}

public enum VolumeStatus: String, Sendable {
    case below, within, above
}

public enum MuscleVolume {
    public static let primaryWeight = 1.0
    public static let secondaryWeight = 0.5
    public static let defaultTarget: ClosedRange<Double> = 10...20

    /// Gewichtete Sätze pro Muskel (primär 1, sekundär 0,5).
    public static func sets(from work: [MuscleWork]) -> [MuscleGroup: Double] {
        var result: [MuscleGroup: Double] = [:]
        for item in work where item.workingSets > 0 {
            let count = Double(item.workingSets)
            for muscle in item.primary {
                result[muscle, default: 0] += count * primaryWeight
            }
            for muscle in item.secondary where !item.primary.contains(muscle) {
                result[muscle, default: 0] += count * secondaryWeight
            }
        }
        return result
    }

    public static func status(sets: Double, target: ClosedRange<Double> = defaultTarget) -> VolumeStatus {
        if sets < target.lowerBound { return .below }
        if sets > target.upperBound { return .above }
        return .within
    }

    /// Erholung pro Muskel zwischen 0 (gerade belastet) und 1 (erholt).
    /// Benötigte Zeit: 48 h plus 3 h pro gewichtetem Satz, maximal 72 h.
    public static func recovery(work: [MuscleWork], now: Date) -> [MuscleGroup: Double] {
        var lastDate: [MuscleGroup: Date] = [:]
        for item in work where item.workingSets > 0 {
            for muscle in item.primary + item.secondary {
                if item.date > (lastDate[muscle] ?? .distantPast) {
                    lastDate[muscle] = item.date
                }
            }
        }
        let calendar = Calendar(identifier: .gregorian)
        var result: [MuscleGroup: Double] = [:]
        for muscle in MuscleGroup.allCases {
            guard let date = lastDate[muscle] else {
                result[muscle] = 1
                continue
            }
            let sameDay = work.filter { calendar.isDate($0.date, inSameDayAs: date) }
            let load = sets(from: sameDay)[muscle] ?? 0
            let needed = min(72, 48 + load * 3) * 3600
            let elapsed = now.timeIntervalSince(date)
            result[muscle] = min(1, max(0, elapsed / needed))
        }
        return result
    }
}
