import SwiftUI
import SwiftData

struct PlanDetailView: View {
    @Bindable var plan: Plan

    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var appState
    @Query(sort: \WorkoutSession.startedAt, order: .reverse) private var sessions: [WorkoutSession]

    @State private var pickerDay: PlanDay?
    @State private var editing: PlanExercise?
    @State private var renaming: PlanDay?
    @State private var draftName = ""
    @State private var blockedBy: WorkoutSession?

    var body: some View {
        let next = PlanService.nextDay(in: plan, sessions: sessions)

        List {
            ForEach(plan.sortedDays) { day in
                Section {
                    ForEach(day.sortedExercises) { planned in
                        Button {
                            editing = planned
                        } label: {
                            PlannedRow(planned: planned)
                        }
                        .foregroundStyle(Color.primary)
                    }
                    .onDelete { offsets in
                        let items = day.sortedExercises
                        for index in offsets { PlanService.delete(items[index], in: context) }
                    }
                    .onMove { source, destination in
                        PlanService.moveExercises(in: day, from: source, to: destination)
                    }

                    Button {
                        pickerDay = day
                    } label: {
                        Label("Übung hinzufügen", systemImage: "plus")
                            .font(.subheadline)
                    }
                } header: {
                    dayHeader(day, isNext: day.id == next?.id && plan.sortedDays.count > 1)
                }
            }

            Section {
                Button {
                    PlanService.addDay(to: plan, in: context)
                } label: {
                    Label("Trainingstag hinzufügen", systemImage: "plus.rectangle.on.rectangle")
                }
            }
        }
        .navigationTitle($plan.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarRole(.editor)
        .toolbar {
            EditButton()
        }
        .sheet(item: $pickerDay) { day in
            ExercisePickerView { exercises in
                PlanService.add(exercises, to: day, in: context)
            }
        }
        .sheet(item: $editing) { planned in
            PlanExerciseEditor(planned: planned)
                .presentationDetents([.medium])
        }
        .alert("Tag umbenennen", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Name", text: $draftName)
            Button("Sichern") {
                renaming?.name = draftName.trimmingCharacters(in: .whitespaces)
                renaming = nil
            }
            Button("Abbrechen", role: .cancel) { renaming = nil }
        }
        .alert("Es läuft bereits ein Training", isPresented: Binding(get: { blockedBy != nil }, set: { if !$0 { blockedBy = nil } })) {
            Button("Fortsetzen") {
                appState.presentedWorkout = blockedBy
                blockedBy = nil
            }
            Button("Abbrechen", role: .cancel) { blockedBy = nil }
        } message: {
            Text("Beende zuerst „\(blockedBy?.title ?? "")“, bevor du ein neues startest.")
        }
    }

    private func dayHeader(_ day: PlanDay, isNext: Bool) -> some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(day.name)
                    .font(.headline)
                    .foregroundStyle(Color.primary)
                if isNext {
                    Text("Als Nächstes")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tint)
                }
            }
            Spacer()
            Menu {
                Button {
                    draftName = day.name
                    renaming = day
                } label: {
                    Label("Umbenennen", systemImage: "pencil")
                }
                Button {
                    PlanService.move(day, by: -1)
                } label: {
                    Label("Nach oben", systemImage: "arrow.up")
                }
                Button {
                    PlanService.move(day, by: 1)
                } label: {
                    Label("Nach unten", systemImage: "arrow.down")
                }
                Divider()
                Button(role: .destructive) {
                    PlanService.delete(day, in: context)
                } label: {
                    Label("Tag löschen", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .imageScale(.large)
                    .foregroundStyle(Color.secondary)
            }
            Button("Starten") { start(day) }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.small)
                .disabled((day.exercises ?? []).isEmpty)
                .padding(.leading, 8)
        }
        .textCase(nil)
        .padding(.bottom, 2)
    }

    private func start(_ day: PlanDay) {
        if let active = sessions.first(where: { !$0.isFinished }) {
            blockedBy = active
            return
        }
        appState.presentedWorkout = WorkoutService.start(from: day, in: context)
    }
}

private struct PlannedRow: View {
    let planned: PlanExercise

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(planned.exercise?.name ?? "Unbekannte Übung")
            Text(PlanText.summary(planned))
                .font(.caption)
                .foregroundStyle(Color.secondary)
                .monospacedDigit()
        }
    }
}

enum PlanText {
    static func summary(_ planned: PlanExercise) -> String {
        let reps = planned.repLower == planned.repUpper ? "\(planned.repLower)" : "\(planned.repLower)–\(planned.repUpper)"
        let unit = planned.exercise?.tracking == .duration ? "s" : "Wdh."
        return "\(planned.targetSets) × \(reps) \(unit) · Pause \(rest(planned.restSeconds))"
    }

    static func rest(_ seconds: Int) -> String {
        seconds >= 60 ? String(format: "%d:%02d", seconds / 60, seconds % 60) : "\(seconds) s"
    }
}

/// Zielsätze, Wiederholungsbereich und Pause einer Übung im Plan.
struct PlanExerciseEditor: View {
    @Bindable var planned: PlanExercise
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper(value: $planned.targetSets, in: 1...10) {
                        LabeledContent("Sätze", value: "\(planned.targetSets)")
                    }
                    Stepper(value: $planned.repLower, in: 1...max(1, planned.repUpper)) {
                        LabeledContent("Wdh. von", value: "\(planned.repLower)")
                    }
                    Stepper(value: $planned.repUpper, in: planned.repLower...100) {
                        LabeledContent("Wdh. bis", value: "\(planned.repUpper)")
                    }
                    Stepper(value: $planned.restSeconds, in: 15...600, step: 15) {
                        LabeledContent("Pause", value: PlanText.rest(planned.restSeconds))
                    }
                }
            }
            .navigationTitle(planned.exercise?.name ?? "Übung")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                }
            }
        }
    }
}
