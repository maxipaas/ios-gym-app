import SwiftUI
import Observation

/// App-weiter Zustand: welches Training gerade im Vollbild offen ist.
/// So kann ein Training aus jedem Tab gestartet werden.
@MainActor
@Observable
final class AppState {
    var presentedWorkout: WorkoutSession?
}

/// Einstellungen in UserDefaults.
enum Prefs {
    static let autoRestTimer = "autoRestTimer"
    static let barWeight = "barWeight"
    static let availablePlates = "availablePlates"
    static let runVoice = "runVoice"
    static let appearance = "appearance"
    static let coachEnabled = "coachEnabled"

    // Kalorienrechner
    static let sex = "profile.sex"
    static let birthYear = "profile.birthYear"
    static let heightCm = "profile.heightCm"
    static let activity = "profile.activity"
    static let goalRate = "profile.goalRate"
    static let fallbackWeight = "profile.fallbackWeight"
    static let bodyFat = "profile.bodyFat"
    static let dailyActivity = "profile.dailyActivity"
    static let strengthSessions = "profile.strengthSessions"
    static let strengthMinutes = "profile.strengthMinutes"
    static let runKm = "profile.runKm"
    static let calorieSetupDone = "profile.calorieSetupDone"

    static let defaultPlates = "25,20,15,10,5,2.5,1.25"

    static func plates(from text: String) -> [Double] {
        text.split(separator: ",").compactMap { Double($0) }.sorted(by: >)
    }

    static func text(from plates: [Double]) -> String {
        plates.sorted(by: >).map { KgFormatPlain.string($0) }.joined(separator: ",")
    }
}

/// Punkt statt Komma, nur für die Speicherung.
private enum KgFormatPlain {
    static func string(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(value)
    }
}

/// Erscheinungsbild der App. Standard ist Dunkel.
enum Appearance: String, CaseIterable, Identifiable {
    case dark, light, system

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dark: "Dunkel"
        case .light: "Hell"
        case .system: "System"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .dark: .dark
        case .light: .light
        case .system: nil
        }
    }
}
