import SwiftUI
import Charts
import IronmileCore

/// Kraftkurve, Prognose und Trainingsgewichte einer Übung. Liefert mehrere List-Sections.
struct StrengthProgressSections: View {
    let history: [SessionSample]
    let weightStep: Double

    enum Metric: String, CaseIterable, Identifiable {
        case oneRepMax = "Maximalkraft"
        case topWeight = "Schwerstes Gewicht"
        case volume = "Volumen"

        var id: String { rawValue }

        var short: String {
            switch self {
            case .oneRepMax: "Max"
            case .topWeight: "Top-Gewicht"
            case .volume: "Volumen"
            }
        }
    }

    @State private var metric: Metric = .oneRepMax
    @State private var range: ChartRange = .quarter

    private var bests: [DatedValue] { OneRepMax.sessionBests(history) }

    var body: some View {
        let forecast = StrengthForecast.make(history: bests, now: Date())
        let current = forecast?.currentEstimate ?? bests.last?.value

        Section {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top) {
                    HeadlineValue(
                        value: headlineValue(current: current),
                        unit: "kg",
                        caption: metric.rawValue
                    )
                    Spacer()
                    if metric == .oneRepMax {
                        TrendBadge(forecast: forecast)
                    }
                }

                chart(forecast: metric == .oneRepMax && range != .month ? forecast : nil)
                    .frame(height: 200)

                Picker("Zeitraum", selection: $range) {
                    ForEach(ChartRange.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            .padding(.vertical, 6)
        } header: {
            HStack {
                Text("Kraftentwicklung")
                Spacer()
                Picker("Wert", selection: $metric) {
                    ForEach(Metric.allCases) { Text($0.short).tag($0) }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .font(.subheadline)
            }
        }

        Section {
            if let forecast {
                ForEach(forecast.projections, id: \.weeksAhead) { point in
                    HStack {
                        Text("In \(point.weeksAhead) Wochen")
                        Spacer()
                        VStack(alignment: .trailing, spacing: 1) {
                            Text("≈ \(KgFormat.string(roundToStep(point.value, step: 0.5))) kg")
                                .fontWeight(.semibold)
                            Text("\(KgFormat.string(point.low.rounded())) – \(KgFormat.string(point.high.rounded())) kg")
                                .font(.caption)
                                .foregroundStyle(Color.secondary)
                        }
                        .monospacedDigit()
                    }
                }
            } else {
                let missing = max(StrengthForecast.minimumSessions - bests.count, 1)
                Text(missing == 1 ? "Noch 1 Training, dann gibt es eine Prognose." : "Noch \(missing) Trainings, dann gibt es eine Prognose.")
                    .foregroundStyle(Color.secondary)
            }
        } header: {
            Text("Prognose Maximalkraft")
        } footer: {
            if forecast != nil {
                Text("Aus deinen letzten 12 Wochen, neuere Trainings zählen stärker. Mehr als 1,5 % pro Woche gilt als unrealistisch und wird gedeckelt.")
            }
        }

        if let current {
            Section {
                ForEach([1, 3, 5, 8, 10, 12], id: \.self) { reps in
                    LabeledContent(reps == 1 ? "1 Wdh." : "\(reps) Wdh.") {
                        Text("\(KgFormat.string(roundToStep(OneRepMax.weight(forReps: reps, oneRepMax: current), step: weightStep))) kg")
                            .monospacedDigit()
                    }
                }
            } header: {
                Text("Maximalgewicht je Wiederholungen")
            } footer: {
                Text("Geschätzt aus deiner aktuellen Maximalkraft. Für Arbeitssätze mit 1–2 Wdh. Reserve etwa 5–10 % abziehen.")
            }
        }
    }

    private func values() -> [DatedValue] {
        switch metric {
        case .oneRepMax:
            return bests
        case .topWeight:
            return history.compactMap { session in
                session.workingSets.map(\.weight).max().map { DatedValue(date: session.date, value: $0) }
            }
        case .volume:
            return history.map { session in
                DatedValue(date: session.date, value: session.workingSets.map(\.volume).reduce(0, +))
            }
        }
    }

    private func headlineValue(current: Double?) -> String {
        switch metric {
        case .oneRepMax:
            return current.map { KgFormat.string(roundToStep($0, step: 0.5)) } ?? "–"
        case .topWeight, .volume:
            return values().last.map { KgFormat.string($0.value) } ?? "–"
        }
    }

    @ViewBuilder
    private func chart(forecast: StrengthForecast?) -> some View {
        let points = values().filter { range.contains($0.date) }
        let projections = (forecast?.projections ?? []).filter { $0.weeksAhead <= 8 }
        let domain = paddedDomain(points.map(\.value) + projections.flatMap { [$0.low, $0.high] })

        if points.isEmpty {
            ContentUnavailableView("Keine Daten im Zeitraum", systemImage: "chart.xyaxis.line")
        } else {
            Chart {
                ForEach(points, id: \.date) { point in
                    LineMark(x: .value("Datum", point.date), y: .value(metric.rawValue, point.value))
                        .interpolationMethod(.monotone)
                        .foregroundStyle(Color.accentColor)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    PointMark(x: .value("Datum", point.date), y: .value(metric.rawValue, point.value))
                        .symbolSize(18)
                        .foregroundStyle(Color.accentColor)
                }

                if let last = points.last, !projections.isEmpty {
                    let startValue = forecast?.currentEstimate ?? last.value
                    let startMargin = (projections[0].high - projections[0].low) / 2 * 0.6
                    let band = [ForecastPoint(weeksAhead: 0, date: last.date, value: startValue, low: startValue - startMargin, high: startValue + startMargin)] + projections
                    ForEach(band, id: \.weeksAhead) { point in
                        AreaMark(
                            x: .value("Datum", point.date),
                            yStart: .value("Untergrenze", point.low),
                            yEnd: .value("Obergrenze", point.high),
                            series: .value("Reihe", "Band")
                        )
                        .foregroundStyle(Color.accentColor.opacity(0.12))
                        .interpolationMethod(.monotone)
                    }
                    ForEach([DatedValue(date: last.date, value: forecast?.currentEstimate ?? last.value)]
                            + projections.map { DatedValue(date: $0.date, value: $0.value) }, id: \.date) { point in
                        LineMark(
                            x: .value("Datum", point.date),
                            y: .value("Prognose", point.value),
                            series: .value("Reihe", "Prognose")
                        )
                        .foregroundStyle(Color.accentColor.opacity(0.6))
                        .lineStyle(StrokeStyle(lineWidth: 2, dash: [4, 4]))
                    }
                }
            }
            .chartYScale(domain: domain)
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                }
            }
            .chartYAxis {
                AxisMarks(position: .trailing, values: .automatic(desiredCount: 4))
            }
            .accessibilityLabel("\(metric.rawValue) im Verlauf")
        }
    }
}
