import Foundation

public struct PlateLoadout: Equatable, Sendable {
    /// Scheiben pro Seite, schwerste zuerst.
    public var perSide: [Double]
    public var achievedTotal: Double
    /// Differenz zum Zielgewicht, die mit den Scheiben nicht erreichbar ist.
    public var remainder: Double
}

public enum PlateCalculator {
    public static let standardPlates: [Double] = [25, 20, 15, 10, 5, 2.5, 1.25]

    public static func loadout(target: Double, bar: Double = 20, plates: [Double] = standardPlates) -> PlateLoadout {
        guard target > bar else {
            return PlateLoadout(perSide: [], achievedTotal: bar, remainder: target - bar)
        }
        var remaining = (target - bar) / 2
        var result: [Double] = []
        for plate in plates.sorted(by: >) where plate > 0 {
            while remaining + 1e-9 >= plate {
                result.append(plate)
                remaining -= plate
            }
        }
        let achieved = bar + 2 * result.reduce(0, +)
        return PlateLoadout(perSide: result, achievedTotal: achieved, remainder: target - achieved)
    }
}

public struct WarmupSet: Equatable, Sendable {
    public var weight: Double
    public var reps: Int
    /// Anteil am Arbeitsgewicht, `nil` für die leere Stange.
    public var percent: Double?
}

public enum WarmupCalculator {
    public static let ramps: [(percent: Double, reps: Int)] = [(0.4, 8), (0.6, 5), (0.8, 3)]

    /// Aufwärmrampe: leere Stange, dann 40 %, 60 %, 80 % des Arbeitsgewichts.
    public static func ramp(workingWeight: Double, bar: Double = 20, step: Double = 2.5) -> [WarmupSet] {
        guard workingWeight > bar else { return [] }
        var sets = [WarmupSet(weight: bar, reps: 10, percent: nil)]
        for ramp in ramps {
            let weight = roundToStep(workingWeight * ramp.percent, step: step)
            if let last = sets.last, weight > last.weight, weight < workingWeight {
                sets.append(WarmupSet(weight: weight, reps: ramp.reps, percent: ramp.percent))
            }
        }
        return sets
    }
}
