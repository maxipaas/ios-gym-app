import SwiftUI
import SwiftData
import IronmileCore

struct WorkoutHomeView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \WorkoutSession.startedAt, order: .reverse) private var sessions: [WorkoutSession]
    @Query private var runs: [Run]
    @Query(sort: \Plan.createdAt) private var plans: [Plan]
    @Environment(AppState.self) private var appState

    private var active: WorkoutSession? { sessions.first { !$0.isFinished } }
    private var finished: [WorkoutSession] { sessions.filter(\.isFinished) }

    private var strengthByDay: [Date: Int] {
        finished.reduce(into: [:]) { result, session in
            result[Calendar.current.startOfDay(for: session.startedAt), default: 0] += session.completedWorkingSets.count
        }
    }

    private var runsByDay: [Date: Double] {
        runs.filter { $0.endedAt != nil }.reduce(into: [:]) { result, run in
            result[Calendar.current.startOfDay(for: run.startedAt), default: 0] += run.distance
        }
    }

    var body: some View {
        NavigationStack {
            List {
                startSection

                Section("Aktivität") {
                    ActivityHeatmapView(strength: strengthByDay, runs: runsByDay)
                }

                weekSection

                if finished.isEmpty {
                    Section {
                        Text("Abgeschlossene Trainings erscheinen hier.")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    ForEach(monthGroups, id: \.month) { group in
                        Section(DateText.month(group.month)) {
                            ForEach(group.sessions) { session in
                                NavigationLink(value: session) {
                                    WorkoutRow(session: session)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Training")
            .navigationDestination(for: WorkoutSession.self) { session in
                WorkoutDetailView(session: session) { template in
                    if let active {
                        appState.presentedWorkout = active
                    } else {
                        appState.presentedWorkout = WorkoutService.repeatWorkout(template, in: context)
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        ExerciseLibraryView()
                    } label: {
                        Label("Übungen", systemImage: "books.vertical")
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var startSection: some View {
        Section {
            if let active {
                Button {
                    appState.presentedWorkout = active
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(active.title)
                                .font(.headline)
                                .foregroundStyle(Color.primary)
                            Text("Läuft seit \(Text(active.startedAt, style: .timer))")
                                .font(.subheadline)
                                .foregroundStyle(Color.secondary)
                                .monospacedDigit()
                        }
                        Spacer()
                        Text("Fortsetzen")
                            .font(.subheadline.weight(.semibold))
                    }
                }
            } else {
                if let plan = PlanService.currentPlan(plans, sessions: sessions),
                   let day = PlanService.nextDay(in: plan, sessions: sessions),
                   !(day.exercises ?? []).isEmpty {
                    Button {
                        appState.presentedWorkout = WorkoutService.start(from: day, in: context)
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "play.fill")
                                .font(.headline)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(day.name)
                                    .font(.headline)
                                Text("Als Nächstes · \(plan.name)")
                                    .font(.subheadline)
                                    .foregroundStyle(Color.secondary)
                            }
                        }
                    }
                }
                Button {
                    appState.presentedWorkout = WorkoutService.startEmpty(in: context)
                } label: {
                    Label("Leeres Training starten", systemImage: "plus")
                        .font(plans.isEmpty ? .headline : .body)
                }
            }
        }
    }

    private var weekSection: some View {
        let weekStart = Calendar.current.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date()
        let week = finished.filter { $0.startedAt >= weekStart }
        let sets = week.reduce(0) { $0 + $1.completedWorkingSets.count }
        let volume = week.reduce(0) { $0 + $1.totalVolume }
        return Section("Diese Woche") {
            HStack {
                StatView(label: "Trainings", value: "\(week.count)")
                StatView(label: "Sätze", value: "\(sets)")
                StatView(label: "Volumen", value: KgFormat.volume(volume))
            }
            .padding(.vertical, 2)
        }
    }

    private var monthGroups: [(month: Date, sessions: [WorkoutSession])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: finished) { session in
            calendar.dateInterval(of: .month, for: session.startedAt)?.start ?? session.startedAt
        }
        return grouped.keys.sorted(by: >).map { ($0, grouped[$0] ?? []) }
    }
}

private struct WorkoutRow: View {
    let session: WorkoutSession

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(session.title)
                .font(.headline)
            Text(DateText.day(session.startedAt))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            let sets = session.completedWorkingSets.count
            Text("\(DateText.duration(session.duration)) · \(sets == 1 ? "1 Satz" : "\(sets) Sätze") · \(KgFormat.volume(session.totalVolume))")
                .font(.caption)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
        .padding(.vertical, 2)
    }
}
