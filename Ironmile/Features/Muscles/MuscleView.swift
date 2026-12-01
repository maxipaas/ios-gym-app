import SwiftUI
import SwiftData
import IronmileCore

/// Muskel-Heatmap: Wochenvolumen oder Erholung pro Muskel.
struct MuscleView: View {
    enum Mode: String, CaseIterable, Identifiable {
        case volume = "Volumen"
        case recovery = "Erholung"
        var id: Self { self }
    }

    @Query(sort: \WorkoutSession.startedAt) private var sessions: [WorkoutSession]
    @State private var mode: Mode = .volume

    var body: some View {
        let report = MuscleService.report(sessions: sessions)

        List {
            Group {
                Section {
                    VStack(spacing: 18) {
                        Picker("Ansicht", selection: $mode.animation(.snappy)) {
                            ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)

                        BodyDiagramPair { muscle in color(for: muscle, in: report) }
                            .frame(height: 290)

                        MuscleLegend(mode: mode)
                    }
                    .padding(.vertical, 8)
                } footer: {
                    Text(mode == .volume
                         ? "Arbeitssätze der letzten 7 Tage. Ein Hauptmuskel zählt 1, ein Hilfsmuskel 0,5. Ziel sind 10–20 Sätze pro Woche."
                         : "Nach dem Training braucht ein Muskel etwa 48–72 Stunden, je mehr Sätze, desto länger.")
                }

                switch mode {
                case .volume:
                    Section("Sätze pro Muskel") {
                        ForEach(MuscleFamily.allCases.flatMap { family in MuscleGroup.allCases.filter { $0.family == family } }) { muscle in
                            MuscleVolumeRow(name: muscle.displayName, sets: report.sets(for: muscle), target: report.target)
                        }
                    }
                case .recovery:
                    Section("Heute gut trainierbar") {
                        if report.readyFamilies.isEmpty {
                            Text("Alle Muskelgruppen erholen sich noch.")
                                .foregroundStyle(Color.secondary)
                        }
                        ForEach(report.readyFamilies) { family in
                            Label {
                                Text(family.displayName)
                            } icon: {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                            }
                        }
                    }
                    if !report.recovering.isEmpty {
                        Section("Noch in Erholung") {
                            ForEach(report.recovering) { muscle in
                                RecoveryRow(name: muscle.displayName, value: report.recovery(for: muscle))
                            }
                        }
                    }
                }
            }
            .glassRows()
        }
        .glassListBackground(tint: Brand.blue, secondary: Color.indigo)
        .navigationTitle("Muskeln")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func color(for muscle: MuscleGroup, in report: MuscleReport) -> Color {
        switch mode {
        case .volume: MuscleColors.volume(sets: report.sets(for: muscle))
        case .recovery: MuscleColors.recovery(report.recovery(for: muscle))
        }
    }
}

/// Vorschau für die Analyse-Übersicht.
struct MuscleOverviewRow: View {
    let report: MuscleReport

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            BodyDiagramPair(showsLabels: false) { MuscleColors.volume(sets: report.sets(for: $0)) }
                .frame(height: 190)
            VStack(alignment: .leading, spacing: 4) {
                Text("\(report.trainedMuscleCount) von \(MuscleGroup.allCases.count) Muskeln trainiert")
                    .font(.headline)
                Text(report.readyFamilies.isEmpty
                     ? "Alle Muskelgruppen erholen sich noch."
                     : "Heute gut trainierbar: " + report.readyFamilies.prefix(3).map(\.displayName).joined(separator: ", "))
                    .font(.subheadline)
                    .foregroundStyle(Color.secondary)
            }
        }
        .padding(.vertical, 10)
    }
}

/// Muskeln einer Übung: Hauptmuskeln kräftig, Hilfsmuskeln hell.
struct ExerciseMuscleSection: View {
    let primary: [MuscleGroup]
    let secondary: [MuscleGroup]

    var body: some View {
        Section("Muskeln") {
            VStack(spacing: 14) {
                BodyDiagramPair { muscle in
                    if primary.contains(muscle) { return MuscleColors.volume }
                    if secondary.contains(muscle) { return MuscleColors.volume.opacity(0.4) }
                    return MuscleColors.idle
                }
                .frame(height: 220)
                HStack(spacing: 18) {
                    LegendDot(color: MuscleColors.volume, label: "Hauptmuskel")
                    if !secondary.isEmpty {
                        LegendDot(color: MuscleColors.volume.opacity(0.4), label: "Hilfsmuskel")
                    }
                }
            }
            .padding(.vertical, 8)
        }
    }
}

private struct MuscleLegend: View {
    let mode: MuscleView.Mode

    var body: some View {
        switch mode {
        case .volume:
            HStack(spacing: 8) {
                Text("0")
                LinearGradient(
                    colors: [MuscleColors.volume(sets: 1), MuscleColors.volume(sets: 20)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(height: 6)
                .clipShape(.capsule)
                Text("20+ Sätze")
            }
            .font(.caption)
            .foregroundStyle(Color.secondary)
        case .recovery:
            HStack(spacing: 18) {
                LegendDot(color: MuscleColors.recovery(0), label: "Frisch belastet")
                LegendDot(color: MuscleColors.recovery(0.6), label: "Fast erholt")
                LegendDot(color: MuscleColors.idle, label: "Erholt")
            }
        }
    }
}

private struct LegendDot: View {
    let color: Color
    let label: String

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 9, height: 9)
            Text(label)
        }
        .font(.caption)
        .foregroundStyle(Color.secondary)
    }
}

private struct MuscleVolumeRow: View {
    let name: String
    let sets: Double
    let target: ClosedRange<Double>

    /// Balken reicht bis 25 Sätze, der Zielbereich ist hinterlegt.
    private let scale = 25.0

    var body: some View {
        let status = MuscleVolume.status(sets: sets, target: target)

        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(name)
                Spacer()
                Text(sets > 0 ? "\(KgFormat.string(sets)) Sätze" : "–")
                    .monospacedDigit()
                    .foregroundStyle(Color.secondary)
                if sets > 0 {
                    Text(statusText(status))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(statusColor(status))
                        .frame(minWidth: 58, alignment: .trailing)
                }
            }
            GeometryReader { geo in
                let width = geo.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.08))
                    Rectangle()
                        .fill(Color.green.opacity(0.22))
                        .frame(width: width * (target.upperBound - target.lowerBound) / scale)
                        .offset(x: width * target.lowerBound / scale)
                    Capsule()
                        .fill(MuscleColors.volume)
                        .frame(width: width * min(sets / scale, 1))
                }
                .clipShape(.capsule)
            }
            .frame(height: 6)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    private func statusText(_ status: VolumeStatus) -> String {
        switch status {
        case .below: "zu wenig"
        case .within: "im Ziel"
        case .above: "viel"
        }
    }

    private func statusColor(_ status: VolumeStatus) -> Color {
        switch status {
        case .below: .secondary
        case .within: .green
        case .above: .orange
        }
    }
}

private struct RecoveryRow: View {
    let name: String
    let value: Double

    var body: some View {
        HStack {
            Text(name)
            Spacer()
            Gauge(value: value) { EmptyView() }
                .gaugeStyle(.accessoryLinearCapacity)
                .tint(MuscleColors.fatigue)
                .frame(width: 80)
            Text("\(Int((value * 100).rounded())) %")
                .monospacedDigit()
                .foregroundStyle(Color.secondary)
                .frame(width: 44, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(name), \(Int((value * 100).rounded())) Prozent erholt")
    }
}
