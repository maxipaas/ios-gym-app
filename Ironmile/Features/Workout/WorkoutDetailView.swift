import SwiftUI
import SwiftData
import IronmileCore

struct WorkoutDetailView: View {
    let session: WorkoutSession
    let onRepeat: (WorkoutSession) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var confirmingDelete = false

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Text(DateText.day(session.startedAt))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    HStack {
                        StatView(label: "Dauer", value: DateText.duration(session.duration))
                        StatView(label: "Sätze", value: "\(session.completedWorkingSets.count)")
                        StatView(label: "Volumen", value: KgFormat.volume(session.totalVolume))
                    }
                }
                .padding(.vertical, 4)
            }

            ForEach(session.sortedEntries) { entry in
                Section {
                    let tracking = entry.exercise?.tracking ?? .weightReps
                    ForEach(Array(entry.sortedSets.enumerated()), id: \.element.id) { index, set in
                        HStack {
                            Text(set.kind == .working
                                 ? "\(entry.sortedSets[...index].filter { $0.kind != .warmup }.count)"
                                 : set.kind.shortLabel)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(set.kind == .working ? Color.secondary : Color.orange)
                                .frame(width: 28, alignment: .leading)
                            Text(setText(set, tracking: tracking))
                                .monospacedDigit()
                            Spacer()
                            if let estimate = OneRepMax.estimate(set.sample) {
                                Text("e1RM \(KgFormat.string(estimate.rounded()))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                            }
                        }
                    }
                } header: {
                    HStack {
                        Text(entry.exercise?.name ?? "Unbekannte Übung")
                        if entry.supersetGroup != nil {
                            Image(systemName: "link")
                                .foregroundStyle(.tint)
                        }
                    }
                    .font(.headline)
                    .foregroundStyle(Color.primary)
                    .textCase(nil)
                }
            }

            if !session.notes.isEmpty {
                Section("Notiz") {
                    Text(session.notes)
                }
            }

            Section {
                Button {
                    onRepeat(session)
                } label: {
                    Label("Training wiederholen", systemImage: "arrow.clockwise")
                }
            }
        }
        .navigationTitle(session.title)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        editing = true
                    } label: {
                        Label("Bearbeiten", systemImage: "pencil")
                    }
                    Button(role: .destructive) {
                        confirmingDelete = true
                    } label: {
                        Label("Löschen", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .fullScreenCover(isPresented: $editing) {
            ActiveWorkoutView(session: session, mode: .edit)
        }
        .confirmationDialog("Training löschen?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Löschen", role: .destructive) {
                dismiss()
                WorkoutService.discardAfterDismiss(session, in: context)
            }
        } message: {
            Text("Das lässt sich nicht rückgängig machen.")
        }
    }
}
