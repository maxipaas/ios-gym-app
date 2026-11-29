import SwiftUI
import SwiftData
import Charts
import IronmileCore

struct RunHomeView: View {
    @Environment(RunTracker.self) private var tracker
    @Query(sort: \Run.startedAt, order: .reverse) private var allRuns: [Run]
    @State private var chart: ChartKind = .distance

    enum ChartKind: String, CaseIterable, Identifiable {
        case distance = "Kilometer"
        case pace = "Pace"

        var id: String { rawValue }
    }

    private var runs: [Run] { allRuns.filter(\.isFinished) }

    var body: some View {
        NavigationStack {
            List {
                startSection

                if runs.isEmpty {
                    Section {
                        Text("Deine Läufe erscheinen hier, mit Karte, Kilometerzeiten und Bestzeiten.")
                            .foregroundStyle(Color.secondary)
                    }
                } else {
                    overviewSection
                    bestsSection
                    ForEach(monthGroups, id: \.month) { group in
                        Section(DateText.month(group.month)) {
                            ForEach(group.runs) { run in
                                NavigationLink(value: run) {
                                    RunRow(run: run)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Laufen")
            .navigationDestination(for: Run.self) { RunDetailView(run: $0) }
        }
    }

    // MARK: - Start

    private var startSection: some View {
        Section {
            Button {
                tracker.isPresented = true
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: tracker.isActive ? "location.fill" : "play.fill")
                        .font(.title2)
                        .foregroundStyle(.white)
                        .frame(width: 52, height: 52)
                        .background(RunColors.run, in: .circle)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tracker.isActive ? (tracker.state == .paused ? "Lauf pausiert" : "Lauf läuft") : "Lauf starten")
                            .font(.headline)
                            .foregroundStyle(Color.primary)
                        if tracker.isActive {
                            TimelineView(.periodic(from: .now, by: 1)) { context in
                                Text("\(RunMath.formatDuration(tracker.movingTime(at: context.date))) · \(RunMath.formatKilometers(tracker.distance)) km")
                                    .monospacedDigit()
                            }
                            .font(.subheadline)
                            .foregroundStyle(Color.secondary)
                        } else {
                            Text("GPS-Aufzeichnung mit Pace und Kilometerzeiten")
                                .font(.subheadline)
                                .foregroundStyle(Color.secondary)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    // MARK: - Überblick

    private var overviewSection: some View {
        let samples = runs.map(\.summarySample)
        let weeks = RunMath.weeklyDistance(samples, weeks: 12, endingAt: Date())
        let thisWeek = weeks.last?.distance ?? 0
        let finished = weeks.dropLast()
        let average = finished.isEmpty ? 0 : finished.map(\.distance).reduce(0, +) / Double(finished.count)
        let recent = runs.filter { ChartRange.quarter.contains($0.startedAt) }
        let recentPace = RunMath.pace(distance: recent.map(\.distance).reduce(0, +), duration: recent.map(\.duration).reduce(0, +))

        return Section {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    StatView(label: "Diese Woche", value: "\(KgFormat.string((thisWeek / 100).rounded() / 10)) km")
                    StatView(label: "Ø pro Woche", value: "\(KgFormat.string((average / 100).rounded() / 10)) km")
                    StatView(label: "Ø Pace 3M", value: RunMath.formatPace(recentPace))
                }

                Group {
                    switch chart {
                    case .distance: distanceChart(weeks)
                    case .pace: paceChart(recent)
                    }
                }
                .frame(height: 150)

                Picker("Diagramm", selection: $chart) {
                    ForEach(ChartKind.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            .padding(.vertical, 6)
        } header: {
            Text("Letzte 12 Wochen")
        }
    }

    private func distanceChart(_ weeks: [WeekDistance]) -> some View {
        Chart(weeks) { week in
            BarMark(
                x: .value("Woche", week.weekStart, unit: .weekOfYear),
                y: .value("Kilometer", week.distance / 1000)
            )
            .foregroundStyle(week.id == weeks.last?.id ? RunColors.run : RunColors.run.opacity(0.45))
            .clipShape(.rect(cornerRadius: 3))
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .month)) { _ in
                AxisValueLabel(format: .dateTime.month(.abbreviated))
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 3))
        }
    }

    /// Pace pro Lauf, schnellere Läufe stehen oben.
    @ViewBuilder
    private func paceChart(_ recent: [Run]) -> some View {
        let points = recent.compactMap { run in run.averagePace.map { (date: run.startedAt, pace: $0) } }
        if points.count < 2 {
            ContentUnavailableView("Zu wenige Läufe", systemImage: "chart.xyaxis.line")
        } else {
            let domain = paddedDomain(points.map(\.pace), minimumSpan: 30)
            Chart(points, id: \.date) { point in
                LineMark(x: .value("Datum", point.date), y: .value("Pace", point.pace))
                    .interpolationMethod(.monotone)
                    .foregroundStyle(RunColors.run)
                PointMark(x: .value("Datum", point.date), y: .value("Pace", point.pace))
                    .symbolSize(16)
                    .foregroundStyle(RunColors.run)
            }
            .chartYScale(domain: domain.upperBound...domain.lowerBound)
            .chartYAxis {
                AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { value in
                    AxisGridLine()
                    AxisValueLabel {
                        if let seconds = value.as(Double.self) {
                            Text(RunMath.formatPace(seconds))
                        }
                    }
                }
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                    AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                }
            }
        }
    }

    // MARK: - Bestzeiten

    @ViewBuilder
    private var bestsSection: some View {
        let bests = RunMath.personalBests(runs.map { RunSample(date: $0.startedAt, distance: $0.distance, duration: $0.duration, route: $0.route) })
        if !bests.isEmpty {
            Section("Bestzeiten") {
                ForEach(bests) { best in
                    HStack {
                        Text(best.name)
                        Spacer()
                        VStack(alignment: .trailing, spacing: 1) {
                            Text(RunMath.formatDuration(best.time))
                                .fontWeight(.semibold)
                            Text(best.date.formatted(.dateTime.day().month(.abbreviated).year()))
                                .font(.caption)
                                .foregroundStyle(Color.secondary)
                        }
                        .monospacedDigit()
                    }
                }
            }
        }
    }

    private var monthGroups: [(month: Date, runs: [Run])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: runs) { run in
            calendar.dateInterval(of: .month, for: run.startedAt)?.start ?? run.startedAt
        }
        return grouped.keys.sorted(by: >).map { ($0, grouped[$0] ?? []) }
    }
}
