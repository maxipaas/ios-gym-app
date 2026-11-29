import SwiftUI
import SwiftData
import IronmileCore

/// Mehrfachauswahl von Übungen mit Suche und Muskelfilter.
struct ExercisePickerView: View {
    let onAdd: ([Exercise]) -> Void

    @Environment(\.dismiss) private var dismiss
    @Query private var exercises: [Exercise]
    @State private var search = ""
    @State private var family: MuscleFamily?
    @State private var selection: [UUID] = []
    @State private var creating = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(filtered) { exercise in
                    Button {
                        toggle(exercise)
                    } label: {
                        HStack {
                            ExerciseLabel(exercise: exercise)
                            Spacer()
                            if let index = selection.firstIndex(of: exercise.id) {
                                Text("\(index + 1)")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 24, height: 24)
                                    .background(Circle().fill(.tint))
                            } else {
                                Image(systemName: "circle")
                                    .font(.title3)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }

                Section {
                    Button {
                        creating = true
                    } label: {
                        Label("Eigene Übung anlegen", systemImage: "plus")
                    }
                }
            }
            .listStyle(.plain)
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Übung suchen")
            .safeAreaInset(edge: .top, spacing: 0) {
                FamilyFilter(selection: $family)
            }
            .navigationTitle("Übungen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(selection.isEmpty ? "Hinzufügen" : "Hinzufügen (\(selection.count))") {
                        let byID = Dictionary(exercises.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
                        onAdd(selection.compactMap { byID[$0] })
                        dismiss()
                    }
                    .disabled(selection.isEmpty)
                }
            }
            .sheet(isPresented: $creating) {
                ExerciseEditorView(exercise: nil) { created in
                    selection.append(created.id)
                }
            }
        }
    }

    private var filtered: [Exercise] {
        exercises
            .filter { family == nil || $0.family == family }
            .filter { search.isEmpty || $0.name.localizedStandardContains(search) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private func toggle(_ exercise: Exercise) {
        if let index = selection.firstIndex(of: exercise.id) {
            selection.remove(at: index)
        } else {
            selection.append(exercise.id)
        }
    }
}

struct ExerciseLabel: View {
    let exercise: Exercise

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(exercise.name)
                .foregroundStyle(.primary)
            Text("\(exercise.muscleSummary) · \(exercise.equipment.displayName)")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}

/// Horizontale Filterleiste nach Muskelgruppe.
struct FamilyFilter: View {
    @Binding var selection: MuscleFamily?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("Alle", isOn: selection == nil) { selection = nil }
                ForEach(MuscleFamily.allCases) { family in
                    chip(family.displayName, isOn: selection == family) {
                        selection = selection == family ? nil : family
                    }
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
        .background(.bar)
    }

    private func chip(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .foregroundStyle(isOn ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                .background(Capsule().fill(isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(Color(.tertiarySystemFill))))
        }
        .buttonStyle(.plain)
    }
}
