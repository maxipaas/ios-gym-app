import SwiftUI
import SwiftData
import IronmileCore

struct ExerciseDetailView: View {
    let exercise: Exercise

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var confirmingDelete = false

    var body: some View {
        let history = WorkoutService.history(for: exercise)
        let records = PRDetector.records(from: history)

        List {
            Group {
                if exercise.tracking == .weightReps, !history.isEmpty {
                    StrengthProgressSections(history: history, weightStep: exercise.weightStep)
                }

                if exercise.tracking == .weightReps, !records.isEmpty {
                    Section("Bestwerte") {
                        if let best = records.bestOneRepMax, let value = records.bestOneRepMaxValue {
                            recordRow("Maximalkraft", value: "\(KgFormat.string(value.rounded())) kg", detail: best)
                        }
                        if let heaviest = records.heaviest {
                            recordRow("Schwerster Satz", value: KgFormat.set(weight: heaviest.set.weight, reps: heaviest.set.reps), detail: heaviest)
                        }
                        if let volume = records.bestVolume {
                            recordRow("Bestes Satzvolumen", value: "\(KgFormat.string(volume.set.volume)) kg", detail: volume)
                        }
                    }
                }

                if !exercise.primaryMuscles.isEmpty {
                    ExerciseMuscleSection(primary: exercise.primaryMuscles, secondary: exercise.secondaryMuscles)
                }

                Section("Übung") {
                    LabeledContent("Hauptmuskeln", value: exercise.primaryMuscles.map(\.displayName).joined(separator: ", "))
                    if !exercise.secondaryMuscles.isEmpty {
                        LabeledContent("Hilfsmuskeln", value: exercise.secondaryMuscles.map(\.displayName).joined(separator: ", "))
                    }
                    LabeledContent("Equipment", value: exercise.equipment.displayName)
                    LabeledContent("Wiederholungen", value: "\(exercise.repRangeLower)–\(exercise.repRangeUpper)")
                    LabeledContent("Pause", value: "\(exercise.defaultRestSeconds) s")
                }

                if !exercise.notes.isEmpty {
                    Section("Notiz") {
                        Text(exercise.notes)
                    }
                }

                Section("Verlauf") {
                    if history.isEmpty {
                        Text("Noch nicht trainiert.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(Array(history.reversed().enumerated()), id: \.offset) { _, session in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(DateText.shortDay(session.date))
                                    .font(.subheadline.weight(.semibold))
                                Text(session.sets.map { KgFormat.set(weight: $0.weight, reps: $0.reps) }.joined(separator: " · "))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }

                if exercise.isCustom {
                    Section {
                        Button("Übung löschen", role: .destructive) {
                            confirmingDelete = true
                        }
                    }
                }
            }
            .glassRows()
        }
        .glassListBackground(tint: Brand.blue, secondary: Brand.green)
        .navigationTitle(exercise.name)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Bearbeiten") { editing = true }
            }
        }
        .sheet(isPresented: $editing) {
            ExerciseEditorView(exercise: exercise)
        }
        .confirmationDialog("Übung löschen?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Löschen", role: .destructive) {
                dismiss()
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(600))
                    context.delete(exercise)
                    try? context.save()
                }
            }
        } message: {
            Text("Bisherige Trainings bleiben erhalten, zeigen die Übung aber als „Unbekannt“.")
        }
    }

    private func recordRow(_ title: String, value: String, detail: DatedSet) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(DateText.shortDay(detail.date))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(value)
                .font(.body.weight(.semibold))
                .fontDesign(.rounded)
                .monospacedDigit()
        }
    }
}
