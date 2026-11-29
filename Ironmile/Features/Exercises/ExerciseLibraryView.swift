import SwiftUI
import SwiftData
import IronmileCore

struct ExerciseLibraryView: View {
    @Query private var exercises: [Exercise]
    @State private var search = ""
    @State private var family: MuscleFamily?
    @State private var creating = false

    var body: some View {
        List {
            ForEach(sections, id: \.family) { section in
                Section(section.family.displayName) {
                    ForEach(section.exercises) { exercise in
                        NavigationLink {
                            ExerciseDetailView(exercise: exercise)
                        } label: {
                            ExerciseLabel(exercise: exercise)
                        }
                    }
                }
            }
        }
        .searchable(text: $search, prompt: "Übung suchen")
        .safeAreaInset(edge: .top, spacing: 0) {
            FamilyFilter(selection: $family)
        }
        .overlay {
            if sections.isEmpty {
                ContentUnavailableView.search(text: search)
            }
        }
        .navigationTitle("Übungen")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    creating = true
                } label: {
                    Label("Neue Übung", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $creating) {
            ExerciseEditorView(exercise: nil)
        }
    }

    private var sections: [(family: MuscleFamily, exercises: [Exercise])] {
        let visible = exercises
            .filter { family == nil || $0.family == family }
            .filter { search.isEmpty || $0.name.localizedStandardContains(search) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        let grouped = Dictionary(grouping: visible) { $0.family ?? .core }
        return MuscleFamily.allCases.compactMap { family in
            guard let list = grouped[family], !list.isEmpty else { return nil }
            return (family, list)
        }
    }
}
