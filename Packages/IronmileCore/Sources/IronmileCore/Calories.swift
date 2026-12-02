import Foundation

public enum Sex: String, CaseIterable, Codable, Sendable, Identifiable {
    case male
    case female

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .male: "Männlich"
        case .female: "Weiblich"
        }
    }
}

/// Aktivitätsfaktor (PAL) für den Gesamtumsatz.
public enum ActivityLevel: String, CaseIterable, Codable, Sendable, Identifiable {
    case sedentary
    case light
    case moderate
    case active
    case veryActive

    public var id: String { rawValue }

    public var factor: Double {
        switch self {
        case .sedentary: 1.2
        case .light: 1.375
        case .moderate: 1.55
        case .active: 1.725
        case .veryActive: 1.9
        }
    }

    public var displayName: String {
        switch self {
        case .sedentary: "Kaum aktiv"
        case .light: "Leicht aktiv"
        case .moderate: "Mäßig aktiv"
        case .active: "Sehr aktiv"
        case .veryActive: "Extrem aktiv"
        }
    }

    public var detail: String {
        switch self {
        case .sedentary: "Sitzender Alltag, kaum Sport"
        case .light: "1–3 Trainings pro Woche"
        case .moderate: "3–5 Trainings pro Woche"
        case .active: "6–7 Trainings pro Woche"
        case .veryActive: "Körperliche Arbeit plus Training"
        }
    }
}

public struct CalorieInput: Sendable {
    public var sex: Sex
    public var weight: Double
    public var heightCm: Double
    public var age: Int
    public var activity: ActivityLevel
    /// Gewünschte Veränderung in kg pro Woche (negativ = abnehmen).
    public var weeklyChange: Double

    public init(sex: Sex, weight: Double, heightCm: Double, age: Int, activity: ActivityLevel, weeklyChange: Double) {
        self.sex = sex
        self.weight = weight
        self.heightCm = heightCm
        self.age = age
        self.activity = activity
        self.weeklyChange = weeklyChange
    }
}

public struct CalorieResult: Sendable, Equatable {
    /// Grundumsatz in Ruhe.
    public var bmr: Double
    /// Gesamtumsatz zum Gewicht halten.
    public var maintenance: Double
    /// Tägliches Kalorienziel für das gewählte Tempo.
    public var target: Double
    /// Defizit (negativ) oder Überschuss pro Tag.
    public var adjustment: Double
    public var proteinGrams: Double
    public var fatGrams: Double
    public var carbGrams: Double

    /// Unter dem Grundumsatz zu essen ist auf Dauer nicht sinnvoll.
    public var isBelowBMR: Bool { target < bmr }
}

/// Kalorienbedarf nach Mifflin-St Jeor mit Aktivitätsfaktor und Makro-Aufteilung
/// für Kraftsportler (2 g Protein pro kg, mindestens 0,8 g Fett pro kg bzw. 25 % der Energie).
public enum CalorieCalculator {
    public static let proteinPerKg = 2.0
    public static let minFatPerKg = 0.8
    public static let fatEnergyShare = 0.25

    public static func bmr(sex: Sex, weight: Double, heightCm: Double, age: Int) -> Double {
        let base = 10 * weight + 6.25 * heightCm - 5 * Double(age)
        return base + (sex == .male ? 5 : -161)
    }

    public static func calculate(_ input: CalorieInput) -> CalorieResult {
        let bmr = bmr(sex: input.sex, weight: input.weight, heightCm: input.heightCm, age: input.age)
        let maintenance = bmr * input.activity.factor
        return result(bmr: bmr, maintenance: maintenance, weight: input.weight, weeklyChange: input.weeklyChange)
    }

    /// Ziel und Makros aus Grund- und Gesamtumsatz.
    static func result(bmr: Double, maintenance: Double, weight: Double, weeklyChange: Double) -> CalorieResult {
        let adjustment = weeklyChange * WeightTrend.kcalPerKg / 7
        let target = maintenance + adjustment

        let protein = weight * proteinPerKg
        let fat = max(weight * minFatPerKg, target * fatEnergyShare / 9)
        let carbs = max(0, (target - protein * 4 - fat * 9) / 4)

        return CalorieResult(
            bmr: bmr,
            maintenance: maintenance,
            target: target,
            adjustment: adjustment,
            proteinGrams: protein,
            fatGrams: fat,
            carbGrams: carbs
        )
    }

    /// Rundet Kalorien auf 10 kcal, wie man sie praktisch anpeilt.
    public static func rounded(_ kcal: Double) -> Int {
        Int((kcal / 10).rounded() * 10)
    }
}
