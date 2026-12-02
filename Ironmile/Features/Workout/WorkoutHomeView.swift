import SwiftUI
import SwiftData
import IronmileCore

struct WorkoutHomeView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \WorkoutSession.startedAt, order: .reverse) private var sessions: [WorkoutSession]
    @Query private var runs: [Run]
    @Query(sort: \Plan.createdAt) private var plans: [Plan]
    @Environment(AppState.self) private var appState
    @Environment(LaunchHandoff.self) private var launchHandoff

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
                Group {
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
                .glassRows()
            }
            .glassListBackground()
            .navigationTitle("Training")
            .toolbarTitleDisplayMode(.inline)
            .toolbar(removing: .title)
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
                if #available(iOS 26.0, *) {
                    ToolbarItem(placement: .topBarLeading) { logo }
                        .sharedBackgroundVisibility(.hidden)
                } else {
                    ToolbarItem(placement: .topBarLeading) { logo }
                }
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

    private var hasNextPlanDay: Bool {
        guard let plan = PlanService.currentPlan(plans, sessions: sessions),
              let day = PlanService.nextDay(in: plan, sessions: sessions) else { return false }
        return !(day.exercises ?? []).isEmpty
    }

    /// Wortmarke statt Titel. Beim Start landet das Startlogo auf ihrem „I“,
    /// erst dann schiebt sich der Schriftzug heraus.
    private var logo: some View {
        let landed = launchHandoff.stage == .landed
        return IronmileWordmark(
            size: 28,
            fill: .brand,
            revealed: landed,
            showsMark: landed,
            onMarkFrame: { launchHandoff.reportMarkFrame($0) }
        )
        .animation(.spring(duration: 0.5, bounce: 0.2), value: landed)
        .fixedSize()
    }

    @ViewBuilder
    private var startSection: some View {
        Section {
            if let active {
                Button {
                    appState.presentedWorkout = active
                } label: {
                    StartHero(
                        title: active.title,
                        subtitle: Text("Läuft seit \(Text(active.startedAt, style: .timer))"),
                        systemImage: "arrow.forward"
                    )
                }
                .buttonStyle(PressScaleStyle())
                .accessibilityLabel("\(active.title) fortsetzen")
            } else {
                if let plan = PlanService.currentPlan(plans, sessions: sessions),
                   let day = PlanService.nextDay(in: plan, sessions: sessions),
                   !(day.exercises ?? []).isEmpty {
                    let count = day.exercises?.count ?? 0
                    Button {
                        appState.presentedWorkout = WorkoutService.start(from: day, in: context)
                    } label: {
                        StartHero(
                            title: day.name,
                            subtitle: Text("\(plan.name) · \(count == 1 ? "1 Übung" : "\(count) Übungen")"),
                            systemImage: "play.fill"
                        )
                    }
                    .buttonStyle(PressScaleStyle())
                    .accessibilityLabel("\(day.name) starten")
                }
                if hasNextPlanDay {
                    Button {
                        appState.presentedWorkout = WorkoutService.startEmpty(in: context)
                    } label: {
                        Label("Leeres Training starten", systemImage: "plus")
                    }
                } else {
                    // Ohne Plan bleibt der große Start-Knopf, er startet ein freies Training.
                    Button {
                        appState.presentedWorkout = WorkoutService.startEmpty(in: context)
                    } label: {
                        StartHero(
                            title: "Training starten",
                            subtitle: Text("Übungen frei wählen"),
                            systemImage: "play.fill"
                        )
                    }
                    .buttonStyle(PressScaleStyle())
                    .accessibilityLabel("Leeres Training starten")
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

/// Großer Startbereich: Name des nächsten Trainings links, der Start-Knopf rechts.
private struct StartHero: View {
    let title: String
    let subtitle: Text
    let systemImage: String

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.title2.weight(.bold))
                    .fontDesign(.rounded)
                    .foregroundStyle(Color.primary)
                subtitle
                    .font(.subheadline)
                    .foregroundStyle(Color.secondary)
                    .monospacedDigit()
            }
            Spacer(minLength: 12)
            StartOrb(tint: Brand.blue, size: 60) {
                Image(systemName: systemImage)
                    .font(.title2.weight(.semibold))
            }
            .accessibilityHidden(true)
        }
        .padding(.vertical, 12)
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
