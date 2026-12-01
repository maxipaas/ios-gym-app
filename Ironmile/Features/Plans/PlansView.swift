import SwiftUI
import SwiftData

struct PlansView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Plan.createdAt) private var plans: [Plan]
    @State private var path: [Plan] = []
    @State private var choosingTemplate = false
    @State private var showingPlates = false

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Group {
                    ForEach(plans) { plan in
                        NavigationLink(value: plan) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(plan.name)
                                    .font(.headline)
                                Text(plan.sortedDays.map(\.name).joined(separator: " · "))
                                    .font(.subheadline)
                                    .foregroundStyle(Color.secondary)
                                    .lineLimit(1)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                    .onDelete { offsets in
                        for index in offsets { context.delete(plans[index]) }
                    }
                }
                .glassRows()
            }
            .glassListBackground(tint: Brand.blue, secondary: Color.indigo)
            .overlay {
                if plans.isEmpty {
                    ContentUnavailableView {
                        Label("Noch keine Pläne", systemImage: "list.bullet.rectangle")
                    } description: {
                        Text("Mit einem Plan startest du ein Training mit einem Tipp: Übungen, Sätze und Pausen sind schon eingetragen.")
                    } actions: {
                        Button("Vorlage wählen") { choosingTemplate = true }
                            .buttonStyle(.borderedProminent)
                        Button("Eigenen Plan erstellen") { createEmpty() }
                    }
                }
            }
            .navigationTitle("Pläne")
            .navigationDestination(for: Plan.self) { plan in
                PlanDetailView(plan: plan)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showingPlates = true
                    } label: {
                        Label("Scheiben-Rechner", systemImage: "scalemass")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            createEmpty()
                        } label: {
                            Label("Eigener Plan", systemImage: "square.and.pencil")
                        }
                        Button {
                            choosingTemplate = true
                        } label: {
                            Label("Aus Vorlage", systemImage: "doc.on.doc")
                        }
                    } label: {
                        Label("Neuer Plan", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $choosingTemplate) {
                TemplatePickerView { template in
                    path.append(PlanService.create(from: template, in: context))
                }
            }
            .sheet(isPresented: $showingPlates) {
                PlateCalculatorView(initialWeight: 60)
            }
        }
    }

    private func createEmpty() {
        path.append(PlanService.createEmpty(in: context))
    }
}

private struct TemplatePickerView: View {
    let onPick: (PlanTemplate) -> Void
    @Environment(\.dismiss) private var dismiss
    @Query private var exercises: [Exercise]

    var body: some View {
        NavigationStack {
            List(PlanTemplate.all) { template in
                Button {
                    dismiss()
                    onPick(template)
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(template.name)
                            .font(.headline)
                            .foregroundStyle(Color.primary)
                        Text(template.summary)
                            .font(.subheadline)
                            .foregroundStyle(Color.secondary)
                        ForEach(template.days, id: \.name) { day in
                            Text("\(day.name): \(names(day))")
                                .font(.caption)
                                .foregroundStyle(Color.secondary)
                                .lineLimit(2)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("Vorlage wählen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
            }
        }
    }

    private func names(_ day: PlanTemplate.Day) -> String {
        let byKey = Dictionary(exercises.compactMap { e in e.seedKey.map { ($0, e.name) } }, uniquingKeysWith: { a, _ in a })
        return day.exercises.compactMap { byKey[$0.key] }.joined(separator: ", ")
    }
}
