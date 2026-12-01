import SwiftUI
import SwiftData
import Charts
import IronmileCore

struct AnalyticsView: View {
    @Query(sort: \WorkoutSession.startedAt) private var sessions: [WorkoutSession]
    @Query private var exercises: [Exercise]
    @Query(sort: \BodyWeightEntry.date) private var weights: [BodyWeightEntry]
    @AppStorage("profile.fallbackWeight") private var fallbackWeight = 80.0
    @AppStorage(Prefs.coachEnabled) private var coachEnabled = false
    private var profile = CalorieProfile()

    @State private var weekMetric: WeekMetric = .workouts
    @State private var addingWeight = false

    enum WeekMetric: String, CaseIterable, Identifiable {
        case workouts = "Trainings"
        case sets = "Sätze"
        case volume = "Volumen"

        var id: String { rawValue }
    }

    var body: some View {
        let progress = AnalyticsService.progress(for: exercises)
        let weeks = AnalyticsService.weeklyTotals(sessions)

        NavigationStack {
            List {
                Group {
                    overviewSection(weeks)
                    muscleSection
                    bodySection
                    strengthSection(progress)
                    coachSection(progress)
                    recordsSection(progress)
                }
                .glassRows()
            }
            .glassListBackground(tint: Brand.blue, secondary: Color.purple)
            .navigationTitle("Analyse")
            .navigationDestination(for: Exercise.self) { ExerciseDetailView(exercise: $0) }
            .navigationDestination(for: AnalyticsRoute.self) { route in
                switch route {
                case .allStrength: StrengthListView()
                case .allRecords: RecordsView(progress: progress)
                case .muscles: MuscleView()
                }
            }
            .sheet(isPresented: $addingWeight) {
                AddWeightView(lastWeight: weights.last?.weight)
            }
        }
    }

    // MARK: - Überblick

    private func overviewSection(_ weeks: [WeekTotal]) -> some View {
        let values = weeks.map { value(of: $0) }
        let active = weeks.filter { $0.workouts > 0 }.count
        // Die laufende Woche ist noch nicht vorbei und zählt nicht in den Schnitt.
        let finishedWeeks = values.dropLast()
        let average = active > 0 && !finishedWeeks.isEmpty ? finishedWeeks.reduce(0, +) / Double(finishedWeeks.count) : 0

        return Section {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    StatView(label: "Ø pro Woche", value: format(average))
                    StatView(label: "Diese Woche", value: format(values.last ?? 0))
                    StatView(label: "Aktive Wochen", value: "\(active) / \(weeks.count)")
                }

                Chart {
                    ForEach(weeks) { week in
                        BarMark(
                            x: .value("Woche", week.weekStart, unit: .weekOfYear),
                            y: .value(weekMetric.rawValue, value(of: week))
                        )
                        .foregroundStyle(week.id == weeks.last?.id ? Color.accentColor : Color.accentColor.opacity(0.45))
                        .clipShape(.rect(cornerRadius: 3))
                    }
                    if average > 0 {
                        RuleMark(y: .value("Durchschnitt", average))
                            .foregroundStyle(Color.secondary.opacity(0.6))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .month)) { _ in
                        AxisValueLabel(format: .dateTime.month(.abbreviated))
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .trailing, values: .automatic(desiredCount: 3))
                }
                .frame(height: 150)

                Picker("Wert", selection: $weekMetric) {
                    ForEach(WeekMetric.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            .padding(.vertical, 6)
        } header: {
            Text("Letzte 12 Wochen")
        }
    }

    private func value(of week: WeekTotal) -> Double {
        switch weekMetric {
        case .workouts: Double(week.workouts)
        case .sets: Double(week.sets)
        case .volume: week.volume
        }
    }

    private func format(_ value: Double) -> String {
        switch weekMetric {
        case .volume: KgFormat.volume(value)
        case .workouts, .sets: KgFormat.string((value * 10).rounded() / 10)
        }
    }

    // MARK: - Körper

    private var bodySection: some View {
        let summary = WeightTrend.summary(weights.map(\.sample))
        let weight = summary.map { ($0.trend * 10).rounded() / 10 } ?? fallbackWeight
        let calories = CalorieCalculator.calculate(profile.input(weight: weight))
        let recent = WeightTrend.points(weights.map(\.sample)).filter { ChartRange.month.contains($0.date) }

        return Section("Körper") {
            NavigationLink {
                BodyWeightView()
            } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Körpergewicht")
                            .foregroundStyle(Color.primary)
                        if let summary {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text("\(NumberText.oneDecimal(summary.trend)) kg")
                                    .font(.title3.weight(.semibold))
                                    .fontDesign(.rounded)
                                if let change = summary.change30Days {
                                    Text("\(NumberText.signed(change)) kg in 30 Tagen")
                                        .font(.caption)
                                        .foregroundStyle(Color.secondary)
                                }
                            }
                            .monospacedDigit()
                        } else {
                            Text("Noch keine Messung")
                                .font(.subheadline)
                                .foregroundStyle(Color.secondary)
                        }
                    }
                    Spacer(minLength: 8)
                    if recent.count > 1 {
                        Chart(recent, id: \.date) { point in
                            LineMark(x: .value("Datum", point.date), y: .value("Trend", point.trend))
                                .interpolationMethod(.monotone)
                                .foregroundStyle(Color.accentColor)
                        }
                        .chartYScale(domain: paddedDomain(recent.map(\.trend), minimumSpan: 1))
                        .chartXAxis(.hidden)
                        .chartYAxis(.hidden)
                        .frame(width: 80, height: 32)
                        .accessibilityHidden(true)
                    }
                }
                .padding(.vertical, 2)
            }

            Button {
                addingWeight = true
            } label: {
                Label("Gewicht eintragen", systemImage: "plus")
            }

            NavigationLink {
                CalorieCalculatorView()
            } label: {
                LabeledContent("Kalorienbedarf") {
                    Text("\(NumberText.kcal(calories.target)) kcal")
                        .monospacedDigit()
                }
                .foregroundStyle(Color.primary)
            }
        }
    }

    // MARK: - Kraft

    @ViewBuilder
    private func strengthSection(_ progress: [ExerciseProgress]) -> some View {
        Section {
            if progress.isEmpty {
                Text("Schließe ein paar Trainings ab, dann siehst du hier deine Kraftentwicklung.")
                    .foregroundStyle(Color.secondary)
            } else {
                ForEach(progress.prefix(6)) { item in
                    NavigationLink(value: item.exercise) {
                        ExerciseProgressRow(item: item)
                    }
                }
                if progress.count > 6 {
                    NavigationLink("Alle \(progress.count) Übungen", value: AnalyticsRoute.allStrength)
                }
            }
        } header: {
            Text("Kraft")
        } footer: {
            if !progress.isEmpty {
                Text("Max ist deine geschätzte Maximalkraft: das Gewicht, das du genau einmal schaffen würdest (1RM). Berechnet aus deinen Arbeitssätzen, der Trend vergleicht die letzten 12 Wochen.")
            }
        }
    }

    // MARK: - Muskeln

    private var muscleSection: some View {
        Section("Muskeln · 7 Tage") {
            NavigationLink(value: AnalyticsRoute.muscles) {
                MuscleOverviewRow(report: MuscleService.report(sessions: sessions))
            }
        }
    }

    // MARK: - Coach

    @ViewBuilder
    private func coachSection(_ progress: [ExerciseProgress]) -> some View {
        if coachEnabled, !progress.isEmpty {
            let highlights = CoachService.highlights(progress)
            Section {
                if highlights.isEmpty {
                    Text("Alles im Plan. Sammle weiter Wiederholungen, dann schlägt der Coach mehr Gewicht vor.")
                        .foregroundStyle(Color.secondary)
                }
                ForEach(highlights.prefix(6)) { item in
                    NavigationLink(value: item.exercise) {
                        CoachHighlightRow(item: item)
                    }
                }
            } header: {
                HStack(spacing: 6) {
                    CoachSymbol()
                    Text("Coach")
                }
            } footer: {
                if !highlights.isEmpty {
                    Text("Bereit für mehr: alle Arbeitssätze am oberen Ende des Wiederholungsbereichs. Stagniert: seit 3 Trainings keine neue Maximalkraft.")
                }
            }
        }
    }

    // MARK: - Rekorde

    @ViewBuilder
    private func recordsSection(_ progress: [ExerciseProgress]) -> some View {
        let recent = AnalyticsService.recentRecords(progress)
        if !progress.isEmpty {
            Section("Neue Rekorde") {
                if recent.isEmpty {
                    Text("In den letzten 60 Tagen kein neuer Rekord.")
                        .foregroundStyle(Color.secondary)
                }
                ForEach(recent) { item in
                    NavigationLink(value: item.exercise) {
                        RecordRow(item: item)
                    }
                }
                NavigationLink("Alle Bestwerte", value: AnalyticsRoute.allRecords)
            }
        }
    }
}

struct ExerciseProgressRow: View {
    let item: ExerciseProgress

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.exercise.name)
                    .foregroundStyle(Color.primary)
                if let current = item.current {
                    Text("Max ≈ \(KgFormat.string(roundToStep(current, step: 0.5))) kg")
                        .font(.subheadline)
                        .foregroundStyle(Color.secondary)
                        .monospacedDigit()
                }
            }
            Spacer()
            TrendBadge(forecast: item.forecast)
        }
    }
}

private struct RecordRow: View {
    let item: RecordFeedItem

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "trophy.fill")
                .foregroundStyle(.yellow)
                .font(.title3)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.exercise.name)
                    .foregroundStyle(Color.primary)
                Text("\(KgFormat.set(weight: item.event.set.weight, reps: item.event.set.reps)) · \(item.event.kinds.first?.displayName ?? "")")
                    .font(.subheadline)
                    .foregroundStyle(Color.secondary)
                    .monospacedDigit()
            }
            Spacer()
            Text(item.event.date.formatted(.dateTime.day().month(.abbreviated)))
                .font(.caption)
                .foregroundStyle(Color.secondary)
        }
    }
}

/// Unterseiten der Analyse. Alle Links im Stack sind wertbasiert,
/// sonst öffnen Links auf diesen Seiten keine Übung.
enum AnalyticsRoute: Hashable {
    case allStrength, allRecords, muscles
}

/// Alle trainierten Übungen mit Trend.
struct StrengthListView: View {
    @Query private var exercises: [Exercise]
    @State private var search = ""

    var body: some View {
        let progress = AnalyticsService.progress(for: exercises)
            .filter { search.isEmpty || $0.exercise.name.localizedCaseInsensitiveContains(search) }
        List(progress) { item in
            NavigationLink(value: item.exercise) {
                ExerciseProgressRow(item: item)
            }
        }
        .searchable(text: $search, prompt: "Übung suchen")
        .navigationTitle("Kraft")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Bestwerte aller Übungen.
struct RecordsView: View {
    let progress: [ExerciseProgress]

    var body: some View {
        List {
            ForEach(progress.sorted { $0.exercise.name < $1.exercise.name }) { item in
                let records = PRDetector.records(from: item.history)
                NavigationLink(value: item.exercise) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.exercise.name)
                            .foregroundStyle(Color.primary)
                        HStack(spacing: 16) {
                            if let value = records.bestOneRepMaxValue {
                                Label("\(KgFormat.string(roundToStep(value, step: 0.5))) kg", systemImage: "trophy")
                            }
                            if let heaviest = records.heaviest {
                                Label(KgFormat.set(weight: heaviest.set.weight, reps: heaviest.set.reps), systemImage: "scalemass")
                            }
                        }
                        .font(.subheadline)
                        .foregroundStyle(Color.secondary)
                        .monospacedDigit()
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .navigationTitle("Bestwerte")
        .navigationBarTitleDisplayMode(.inline)
    }
}
