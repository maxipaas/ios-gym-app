import SwiftUI
import SwiftData
import Charts
import IronmileCore

/// Gewichtsverlauf mit geglättetem Trend, Tempo und Messungen.
struct BodyWeightView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \BodyWeightEntry.date) private var entries: [BodyWeightEntry]
    @State private var range: ChartRange = .quarter
    @State private var adding = false

    var body: some View {
        let points = WeightTrend.points(entries.map(\.sample))
        let summary = WeightTrend.summary(entries.map(\.sample))

        List {
            if let summary {
                Section {
                    VStack(alignment: .leading, spacing: 16) {
                        HeadlineValue(value: NumberText.oneDecimal(summary.trend), unit: "kg", caption: "Trendgewicht")

                        HStack {
                            StatView(label: "Letzte Messung", value: "\(KgFormat.string(summary.latest.weight)) kg")
                            StatView(label: "30 Tage", value: summary.change30Days.map { "\(NumberText.signed($0)) kg" } ?? "–")
                            StatView(label: "Pro Woche", value: summary.weeklyRate.map { "\(NumberText.signed($0)) kg" } ?? "–")
                        }

                        WeightChart(points: points.filter { range.contains($0.date) })
                            .frame(height: 200)

                        Picker("Zeitraum", selection: $range) {
                            ForEach(ChartRange.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                    }
                    .padding(.vertical, 6)
                } footer: {
                    Text("Die Linie glättet Tagesschwankungen durch Wasser und Essen. Am aussagekräftigsten ist sie, wenn du dich morgens nüchtern wiegst.")
                }

                Section("Einordnung") {
                    Text(Self.insight(summary))
                }
            } else {
                Section {
                    ContentUnavailableView {
                        Label("Noch keine Messung", systemImage: "scalemass")
                    } description: {
                        Text("Trage dein Gewicht ein. Nach ein paar Tagen siehst du, ob du ab- oder zunimmst.")
                    } actions: {
                        Button("Gewicht eintragen") { adding = true }
                            .buttonStyle(.borderedProminent)
                    }
                }
            }

            if !entries.isEmpty {
                Section("Messungen") {
                    let sorted = Array(entries.reversed())
                    ForEach(Array(sorted.enumerated()), id: \.element.id) { index, entry in
                        HStack {
                            Text(DateText.shortDay(entry.date))
                            Spacer()
                            if index + 1 < sorted.count {
                                Text(NumberText.signed(entry.weight - sorted[index + 1].weight))
                                    .font(.caption)
                                    .foregroundStyle(Color.secondary)
                            }
                            Text("\(KgFormat.string(entry.weight)) kg")
                                .fontWeight(.semibold)
                                .frame(minWidth: 70, alignment: .trailing)
                        }
                        .monospacedDigit()
                    }
                    .onDelete { offsets in
                        for index in offsets { context.delete(sorted[index]) }
                        try? context.save()
                    }
                }
            }
        }
        .navigationTitle("Körpergewicht")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    adding = true
                } label: {
                    Label("Gewicht eintragen", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $adding) {
            AddWeightView(lastWeight: entries.last?.weight)
        }
    }

    static func insight(_ summary: WeightSummary) -> String {
        guard let rate = summary.weeklyRate, let balance = summary.dailyEnergyBalance else {
            return "Wiege dich ein paar Mal über mindestens eine Woche, dann zeigt Ironmile dein Tempo."
        }
        if abs(rate) < 0.1 {
            return "Dein Gewicht ist stabil. Du isst ungefähr so viel, wie du verbrauchst."
        }
        let kg = NumberText.oneDecimal(abs(rate))
        let kcal = NumberText.kcal(abs(balance))
        if rate < 0 {
            return "Du nimmst gerade etwa \(kg) kg pro Woche ab. Das entspricht einem Defizit von rund \(kcal) kcal am Tag."
        }
        return "Du nimmst gerade etwa \(kg) kg pro Woche zu. Das entspricht einem Überschuss von rund \(kcal) kcal am Tag."
    }
}

struct WeightChart: View {
    let points: [WeightPoint]

    var body: some View {
        if points.isEmpty {
            ContentUnavailableView("Keine Messungen im Zeitraum", systemImage: "chart.xyaxis.line")
        } else {
            Chart {
                ForEach(points, id: \.date) { point in
                    PointMark(x: .value("Datum", point.date), y: .value("Messung", point.weight))
                        .symbolSize(14)
                        .foregroundStyle(Color.secondary.opacity(0.45))
                }
                ForEach(points, id: \.date) { point in
                    LineMark(x: .value("Datum", point.date), y: .value("Trend", point.trend), series: .value("Reihe", "Trend"))
                        .interpolationMethod(.monotone)
                        .foregroundStyle(Color.accentColor)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                }
            }
            .chartYScale(domain: paddedDomain(points.map(\.weight) + points.map(\.trend)))
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                }
            }
            .chartYAxis {
                AxisMarks(position: .trailing, values: .automatic(desiredCount: 4))
            }
            .accessibilityLabel("Körpergewicht im Verlauf")
        }
    }
}

/// Schnelles Eintragen einer Messung.
struct AddWeightView: View {
    let lastWeight: Double?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var weight = 0.0
    @State private var date = Date()
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        NumberField(placeholder: "0", value: $weight)
                            .font(.system(size: 52, weight: .semibold, design: .rounded))
                            .fixedSize()
                            .focused($focused)
                        Text("kg")
                            .font(.title2)
                            .foregroundStyle(Color.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                Section {
                    DatePicker("Datum", selection: $date, in: ...Date(), displayedComponents: .date)
                }
            }
            .navigationTitle("Gewicht")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") {
                        context.insert(BodyWeightEntry(date: date, weight: weight))
                        try? context.save()
                        dismiss()
                    }
                    .disabled(weight < 20 || weight > 400)
                }
            }
            .onAppear {
                weight = lastWeight ?? 0
                focused = true
            }
        }
        .presentationDetents([.medium])
    }
}
