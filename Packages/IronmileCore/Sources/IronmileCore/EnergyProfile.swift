import Foundation

/// Alltag ohne Sport: wie viel man sich bei Arbeit und Wegen bewegt.
public enum DailyActivity: String, CaseIterable, Codable, Sendable, Identifiable {
    case desk
    case mixed
    case onFeet
    case physical

    public var id: String { rawValue }

    /// Faktor auf den Grundumsatz, ohne Training (PAL für den Alltag).
    public var factor: Double {
        switch self {
        case .desk: 1.2
        case .mixed: 1.35
        case .onFeet: 1.5
        case .physical: 1.7
        }
    }

    public var displayName: String {
        switch self {
        case .desk: "Überwiegend sitzend"
        case .mixed: "Gemischt"
        case .onFeet: "Viel auf den Beinen"
        case .physical: "Körperlich schwer"
        }
    }

    public var detail: String {
        switch self {
        case .desk: "Bürojob, wenig Wege · unter 5.000 Schritte"
        case .mixed: "Mal sitzen, mal gehen · 5.000–8.000 Schritte"
        case .onFeet: "Verkauf, Pflege, Gastro · 8.000–12.000 Schritte"
        case .physical: "Bau, Handwerk, Lager · über 12.000 Schritte"
        }
    }
}

/// Alle Angaben aus dem geführten Kalorienrechner.
public struct EnergyProfile: Sendable, Equatable {
    public var sex: Sex
    public var age: Int
    public var heightCm: Double
    public var weight: Double
    /// Körperfettanteil in Prozent, falls bekannt. Dann wird der Grundumsatz aus der fettfreien Masse berechnet.
    public var bodyFatPercent: Double?
    public var daily: DailyActivity
    public var strengthSessionsPerWeek: Int
    public var strengthMinutesPerSession: Int
    public var runKmPerWeek: Double
    /// Gewünschte Veränderung in kg pro Woche (negativ = abnehmen).
    public var weeklyChange: Double

    public init(
        sex: Sex, age: Int, heightCm: Double, weight: Double, bodyFatPercent: Double? = nil,
        daily: DailyActivity, strengthSessionsPerWeek: Int, strengthMinutesPerSession: Int,
        runKmPerWeek: Double, weeklyChange: Double
    ) {
        self.sex = sex
        self.age = age
        self.heightCm = heightCm
        self.weight = weight
        self.bodyFatPercent = bodyFatPercent
        self.daily = daily
        self.strengthSessionsPerWeek = strengthSessionsPerWeek
        self.strengthMinutesPerSession = strengthMinutesPerSession
        self.runKmPerWeek = runKmPerWeek
        self.weeklyChange = weeklyChange
    }
}

/// Aufschlüsselung des Gesamtumsatzes aus dem geführten Rechner.
public struct EnergyBreakdown: Sendable, Equatable {
    /// Grundumsatz in Ruhe.
    public var bmr: Double
    /// Zusätzlicher Verbrauch im Alltag (Arbeit, Wege, Verdauung).
    public var daily: Double
    /// Krafttraining, auf den Tag gemittelt.
    public var strength: Double
    /// Laufen, auf den Tag gemittelt.
    public var running: Double
    /// Welche Formel den Grundumsatz geliefert hat.
    public var usesLeanMass: Bool
    /// Ziel, Makros, Defizit bzw. Überschuss.
    public var result: CalorieResult

    public var training: Double { strength + running }
    public var maintenance: Double { bmr + daily + training }
}

extension CalorieCalculator {
    /// Krafttraining: rund 5 MET, davon 1 MET Ruhe, der ohnehin im Grundumsatz steckt.
    public static let strengthNetMET = 4.0
    /// Laufen kostet netto etwa 0,9 kcal pro kg Körpergewicht und Kilometer, fast unabhängig vom Tempo.
    public static let runKcalPerKgKm = 0.9

    /// Katch-McArdle: genauer, wenn der Körperfettanteil bekannt ist.
    public static func leanMassBMR(weight: Double, bodyFatPercent: Double) -> Double {
        let leanMass = weight * (1 - bodyFatPercent / 100)
        return 370 + 21.6 * leanMass
    }

    public static func calculate(_ profile: EnergyProfile) -> EnergyBreakdown {
        let usesLeanMass = profile.bodyFatPercent != nil
        let bmr = profile.bodyFatPercent.map { leanMassBMR(weight: profile.weight, bodyFatPercent: $0) }
            ?? bmr(sex: profile.sex, weight: profile.weight, heightCm: profile.heightCm, age: profile.age)

        let daily = bmr * (profile.daily.factor - 1)
        let strengthHours = Double(profile.strengthSessionsPerWeek * profile.strengthMinutesPerSession) / 60
        let strength = strengthHours * strengthNetMET * profile.weight / 7
        let running = profile.runKmPerWeek * runKcalPerKgKm * profile.weight / 7
        let maintenance = bmr + daily + strength + running

        return EnergyBreakdown(
            bmr: bmr,
            daily: daily,
            strength: strength,
            running: running,
            usesLeanMass: usesLeanMass,
            result: result(bmr: bmr, maintenance: maintenance, weight: profile.weight, weeklyChange: profile.weeklyChange)
        )
    }
}
