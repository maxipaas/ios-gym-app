import SwiftUI
import SwiftData
import IronmileCore

/// Zusammenfassung eines Laufs: Karte, Kennzahlen, Kilometerzeiten.
struct RunDetailView: View {
    @Bindable var run: Run
    var onDone: (() -> Void)?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var confirmingDelete = false

    var body: some View {
        let route = run.route
        let track = RunMath.track(from: route)
        let splits = RunMath.splits(track: track)
        let efforts = RunMath.bestEfforts(in: route, date: run.startedAt)

        List {
            if route.count > 1 {
                Section {
                    RouteMapView(route: route, interactive: true)
                        .frame(height: 280)
                        .listRowInsets(EdgeInsets())
                }
            }

            Section {
                VStack(alignment: .leading, spacing: 16) {
                    HeadlineValue(value: RunMath.formatKilometers(run.distance), unit: "km", caption: DateText.day(run.startedAt))
                    HStack {
                        StatView(label: "Zeit", value: RunMath.formatDuration(run.duration))
                        StatView(label: "Ø Pace", value: "\(RunMath.formatPace(run.averagePace)) /km")
                        StatView(label: "Höhenmeter", value: "\(Int(run.elevationGain.rounded())) m")
                    }
                }
                .padding(.vertical, 6)
            }

            if !splits.isEmpty {
                Section {
                    let fastest = splits.min() ?? 0
                    let slowest = splits.max() ?? 1
                    ForEach(Array(splits.enumerated()), id: \.offset) { index, split in
                        SplitRow(kilometer: index + 1, time: split, fastest: fastest, slowest: slowest)
                    }
                    let rest = run.distance - Double(splits.count) * 1000
                    if rest >= 50, let total = track.last?.elapsed {
                        let restTime = total - splits.reduce(0, +)
                        HStack {
                            Text(KgFormat.string((rest / 10).rounded() / 100))
                                .frame(width: 44, alignment: .leading)
                                .foregroundStyle(Color.secondary)
                            Spacer()
                            Text("\(RunMath.formatPace(RunMath.pace(distance: rest, duration: restTime))) /km")
                                .foregroundStyle(Color.secondary)
                        }
                        .font(.subheadline)
                        .monospacedDigit()
                    }
                } header: {
                    Text("Kilometer")
                }
            }

            if !efforts.isEmpty {
                Section("Schnellste Abschnitte") {
                    ForEach(efforts) { effort in
                        LabeledContent(effort.name) {
                            Text(RunMath.formatDuration(effort.time))
                                .monospacedDigit()
                        }
                    }
                }
            }

            Section("Notiz") {
                TextField("Wie lief’s?", text: $run.notes, axis: .vertical)
                    .lineLimit(1...5)
            }

            if onDone == nil {
                Section {
                    Button("Lauf löschen", role: .destructive) {
                        confirmingDelete = true
                    }
                }
            }
        }
        .navigationTitle("Lauf")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let onDone {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig", action: onDone)
                }
            }
        }
        .confirmationDialog("Lauf löschen?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Löschen", role: .destructive) {
                dismiss()
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(600))
                    context.delete(run)
                    try? context.save()
                }
            }
        } message: {
            Text("Das kann nicht rückgängig gemacht werden.")
        }
    }
}

private struct SplitRow: View {
    let kilometer: Int
    let time: TimeInterval
    let fastest: TimeInterval
    let slowest: TimeInterval

    var body: some View {
        // Schnellere Kilometer bekommen einen längeren Balken.
        let span = max(slowest - fastest, 1)
        let fraction = 0.35 + 0.65 * (1 - (time - fastest) / span)
        HStack(spacing: 12) {
            Text("\(kilometer)")
                .frame(width: 24, alignment: .leading)
                .foregroundStyle(Color.secondary)
            GeometryReader { geo in
                Capsule()
                    .fill(time == fastest ? RunColors.run : RunColors.run.opacity(0.35))
                    .frame(width: geo.size.width * fraction, height: 8)
                    .frame(maxHeight: .infinity)
            }
            .frame(height: 20)
            Text(RunMath.formatPace(time))
                .fontWeight(time == fastest ? .semibold : .regular)
                .frame(width: 52, alignment: .trailing)
        }
        .monospacedDigit()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Kilometer \(kilometer): \(RunMath.formatPace(time))")
    }
}
