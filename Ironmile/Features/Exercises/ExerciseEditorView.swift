import SwiftUI
import SwiftData
import IronmileCore

/// Neue Übung anlegen (`exercise == nil`) oder bestehende bearbeiten.
struct ExerciseEditorView: View {
    let exercise: Exercise?
    var onSave: ((Exercise) -> Void)?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var equipment: Equipment = .barbell
    @State private var mechanic: Mechanic = .compound
    @State private var tracking: TrackingType = .weightReps
    @State private var primary: Set<MuscleGroup> = []
    @State private var secondary: Set<MuscleGroup> = []
    @State private var rest = 120
    @State private var step = 2.5
    @State private var repLower = 8
    @State private var repUpper = 12
    @State private var notes = ""

    private static let steps: [Double] = [0.5, 1, 1.25, 2, 2.5, 4, 5, 10]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name)
                    Picker("Equipment", selection: $equipment) {
                        ForEach(Equipment.allCases) { Text($0.displayName).tag($0) }
                    }
                    Picker("Art", selection: $mechanic) {
                        ForEach(Mechanic.allCases) { Text($0.displayName).tag($0) }
                    }
                    Picker("Erfassung", selection: $tracking) {
                        ForEach(TrackingType.allCases) { Text($0.displayName).tag($0) }
                    }
                }

                Section("Muskeln") {
                    NavigationLink {
                        MuscleSelectionView(title: "Hauptmuskeln", selection: $primary)
                    } label: {
                        LabeledContent("Hauptmuskeln", value: summary(primary))
                    }
                    NavigationLink {
                        MuscleSelectionView(title: "Hilfsmuskeln", selection: $secondary)
                    } label: {
                        LabeledContent("Hilfsmuskeln", value: summary(secondary))
                    }
                }

                Section {
                    Stepper(value: $rest, in: 15...600, step: 15) {
                        LabeledContent("Pause", value: restText)
                    }
                    if tracking.hasWeight {
                        Picker("Gewichtsschritt", selection: $step) {
                            ForEach(Self.steps, id: \.self) { Text("\(KgFormat.string($0)) kg").tag($0) }
                        }
                    }
                    Stepper(value: $repLower, in: 1...max(1, repUpper)) {
                        LabeledContent("Wdh. von", value: "\(repLower)")
                    }
                    Stepper(value: $repUpper, in: repLower...100) {
                        LabeledContent("Wdh. bis", value: "\(repUpper)")
                    }
                } header: {
                    Text("Training")
                } footer: {
                    Text("Der Progression-Coach erhöht das Gewicht um den Gewichtsschritt, sobald alle Sätze das obere Ende des Wiederholungsbereichs erreichen.")
                }

                Section("Notiz") {
                    TextField("Ausführung, Einstellungen …", text: $notes, axis: .vertical)
                        .lineLimit(1...6)
                }
            }
            .navigationTitle(exercise == nil ? "Neue Übung" : "Übung bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || primary.isEmpty)
                }
            }
            .onAppear(perform: load)
        }
    }

    private var restText: String {
        rest >= 60 ? String(format: "%d:%02d min", rest / 60, rest % 60) : "\(rest) s"
    }

    private func summary(_ muscles: Set<MuscleGroup>) -> String {
        muscles.isEmpty ? "Keine" : sorted(muscles).map(\.displayName).joined(separator: ", ")
    }

    private func sorted(_ muscles: Set<MuscleGroup>) -> [MuscleGroup] {
        MuscleGroup.allCases.filter(muscles.contains)
    }

    private func load() {
        guard let exercise else { return }
        name = exercise.name
        equipment = exercise.equipment
        mechanic = exercise.mechanic
        tracking = exercise.tracking
        primary = Set(exercise.primaryMuscles)
        secondary = Set(exercise.secondaryMuscles)
        rest = exercise.defaultRestSeconds
        step = exercise.weightStep
        repLower = exercise.repRangeLower
        repUpper = exercise.repRangeUpper
        notes = exercise.notes
    }

    private func save() {
        let target: Exercise
        if let exercise {
            target = exercise
        } else {
            target = Exercise(name: "", isCustom: true)
            context.insert(target)
        }
        target.name = name.trimmingCharacters(in: .whitespaces)
        target.equipment = equipment
        target.mechanic = mechanic
        target.tracking = tracking
        target.primaryMuscles = sorted(primary)
        target.secondaryMuscles = sorted(secondary.subtracting(primary))
        target.defaultRestSeconds = rest
        target.weightStep = step
        target.repRangeLower = repLower
        target.repRangeUpper = repUpper
        target.notes = notes
        try? context.save()
        onSave?(target)
        dismiss()
    }
}

struct MuscleSelectionView: View {
    let title: String
    @Binding var selection: Set<MuscleGroup>

    var body: some View {
        List {
            ForEach(MuscleFamily.allCases) { family in
                Section(family.displayName) {
                    ForEach(MuscleGroup.allCases.filter { $0.family == family }) { muscle in
                        Button {
                            if selection.contains(muscle) {
                                selection.remove(muscle)
                            } else {
                                selection.insert(muscle)
                            }
                        } label: {
                            HStack {
                                Text(muscle.displayName)
                                    .foregroundStyle(.primary)
                                Spacer()
                                if selection.contains(muscle) {
                                    Image(systemName: "checkmark")
                                        .fontWeight(.semibold)
                                        .foregroundStyle(.tint)
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
