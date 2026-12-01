import Foundation
import SwiftData
import IronmileCore

/// Verbindet den Progression-Coach aus IronmileCore mit den gespeicherten Trainings.
/// Der Coach ist optional (Profil → Progression-Coach) und standardmäßig aus.
@MainActor
enum CoachService {
    /// Vorschlag für eine Übung im laufenden Training, aus allen früheren Trainings.
    static func suggestion(for entry: ExerciseEntry, in session: WorkoutSession) -> CoachSuggestion? {
        guard let exercise = entry.exercise,
              [.weightReps, .bodyweightReps].contains(exercise.tracking)
        else { return nil }
        let history = (exercise.entries ?? [])
            .filter { $0.session?.isFinished == true && $0.session?.id != session.id }
            .compactMap(\.sample)
        return ProgressionCoach.suggest(history: history, repRange: repRange(for: entry), increment: exercise.weightStep)
    }

    /// Wiederholungsziel aus dem Plan, sonst das der Übung.
    static func repRange(for entry: ExerciseEntry) -> RepRange {
        if let lower = entry.targetRepsLower, let upper = entry.targetRepsUpper {
            return RepRange(lower: lower, upper: upper)
        }
        return entry.exercise?.repRange ?? .hypertrophy
    }

    /// Offene Arbeitssätze, auf die ein Vorschlag angewendet wird.
    static func openWorkingSets(in entry: ExerciseEntry) -> [SetEntry] {
        entry.sortedSets.filter { !$0.isCompleted && $0.kind != .warmup }
    }

    static func isApplied(_ suggestion: CoachSuggestion, to entry: ExerciseEntry) -> Bool {
        let open = openWorkingSets(in: entry)
        guard !open.isEmpty else { return false }
        return open.allSatisfy { set in
            set.reps == reps(for: set, suggestion)
                && (suggestion.weight <= 0 || abs(set.weight - suggestion.weight) < 0.001)
        }
    }

    /// Schreibt Gewicht und Wiederholungsziel in alle offenen Arbeitssätze.
    /// Bei Körpergewichtsübungen bleibt ein eingetragenes Zusatzgewicht stehen.
    static func apply(_ suggestion: CoachSuggestion, to entry: ExerciseEntry) {
        for set in openWorkingSets(in: entry) {
            if suggestion.weight > 0 { set.weight = suggestion.weight }
            set.reps = reps(for: set, suggestion)
        }
    }

    /// Beim Halten bleiben Sätze, die das Ziel schon übertreffen, unverändert.
    private static func reps(for set: SetEntry, _ suggestion: CoachSuggestion) -> Int {
        suggestion.action == .hold ? max(set.reps, suggestion.targetReps) : suggestion.targetReps
    }

    /// Übersicht für die Analyse: Übungen, die bereit für mehr Gewicht sind oder stagnieren.
    /// Berücksichtigt nur Übungen, die in den letzten 3 Wochen trainiert wurden.
    static func highlights(_ progress: [ExerciseProgress], now: Date = Date()) -> [CoachHighlight] {
        let cutoff = now.addingTimeInterval(-21 * 86_400)
        return progress
            .filter { ($0.lastTrained ?? .distantPast) >= cutoff }
            .compactMap { item -> CoachHighlight? in
                guard let suggestion = ProgressionCoach.suggest(
                    history: item.history,
                    repRange: item.exercise.repRange,
                    increment: item.exercise.weightStep
                ), [.increase, .deload].contains(suggestion.action) else { return nil }
                return CoachHighlight(exercise: item.exercise, suggestion: suggestion)
            }
            .sorted { lhs, rhs in
                if lhs.suggestion.action != rhs.suggestion.action { return lhs.suggestion.action == .increase }
                return lhs.exercise.name < rhs.exercise.name
            }
    }
}

struct CoachHighlight: Identifiable {
    let exercise: Exercise
    let suggestion: CoachSuggestion

    var id: UUID { exercise.id }
}

extension CoachSuggestion {
    /// Kurze Überschrift für die Coach-Karte.
    var headline: String {
        switch action {
        case .increase: "Zeit für mehr"
        case .hold: "Mehr Wiederholungen"
        case .deload: "Deload"
        case .returnFromDeload: "Zurück zum Gewicht"
        }
    }

    /// Ziel als „85 kg × 8“, bei Körpergewicht nur die Wiederholungen.
    var targetText: String {
        weight > 0 ? "\(KgFormat.string(weight)) kg × \(targetReps)" : "\(targetReps) Wdh."
    }

    var symbol: String {
        switch action {
        case .increase: "arrow.up.right"
        case .hold: "plus"
        case .deload: "arrow.down.right"
        case .returnFromDeload: "arrow.uturn.up"
        }
    }

    /// Begründung, nur wenn sie über das Ziel hinaus etwas erklärt.
    var detail: String? {
        switch action {
        case .deload: "Seit \(ProgressionCoach.stagnationSessions) Trainings kein Fortschritt. Leichter trainieren, dann neu angreifen."
        case .returnFromDeload: "Der Deload ist vorbei."
        default: nil
        }
    }
}
