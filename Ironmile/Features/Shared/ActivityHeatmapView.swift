import SwiftUI
import IronmileCore

enum ActivityColors {
    static let strength = Color.accentColor
    static let run = Color.green
}

/// Jahresübersicht im GitHub-Stil: ein Kästchen pro Tag, Kraft blau, Laufen grün,
/// beides diagonal geteilt. Tippen zeigt die Details eines Tages.
struct ActivityHeatmapView: View {
    /// Arbeitssätze pro Tag (Schlüssel: Tagesbeginn).
    let strength: [Date: Int]
    /// Laufmeter pro Tag (Schlüssel: Tagesbeginn).
    let runs: [Date: Double]
    var weekCount = 53

    @State private var selected: ActivityDay?
    @State private var revealed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let cell: CGFloat = 13
    private let gap: CGFloat = 3
    private let monthRowHeight: CGFloat = 14
    private let calendar = Calendar.current

    var body: some View {
        let weeks = ActivityHeatmap.weeks(endingAt: Date(), weekCount: weekCount, strength: strength, runs: runs, calendar: calendar)
        let days = weeks.flatMap { $0 }.compactMap { $0 }
        let activeDays = days.filter { $0.kind != .none }.count

        VStack(alignment: .leading, spacing: 14) {
            header(streak: ActivityHeatmap.weekStreak(weeks), activeDays: activeDays)

            HStack(alignment: .top, spacing: 6) {
                weekdayLabels
                ScrollView(.horizontal, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 4) {
                        monthLabels(weeks)
                        HStack(spacing: gap) {
                            ForEach(weeks.indices, id: \.self) { w in
                                VStack(spacing: gap) {
                                    ForEach(0..<7, id: \.self) { d in
                                        cellView(weeks[w][d])
                                            .scaleEffect(revealed ? 1 : 0.3)
                                            .opacity(revealed ? 1 : 0)
                                            .animation(
                                                .spring(duration: 0.5, bounce: 0.25)
                                                    .delay(Double(w) * 0.012 + Double(d) * 0.02),
                                                value: revealed
                                            )
                                    }
                                }
                            }
                        }
                    }
                }
                .defaultScrollAnchor(.trailing)
            }

            footer
                .font(.caption)
                .foregroundStyle(Color.secondary)
                .frame(height: 16, alignment: .leading)
        }
        .padding(.vertical, 6)
        .onAppear {
            if reduceMotion { revealed = true } else if !revealed {
                // Einmal beim ersten Erscheinen von links nach rechts einblenden.
                Task { @MainActor in revealed = true }
            }
        }
    }

    // MARK: - Teile

    private func header(streak: Int, activeDays: Int) -> some View {
        HStack(alignment: .firstTextBaseline) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "flame.fill")
                    .foregroundStyle(streak > 0 ? AnyShapeStyle(Color.orange.gradient) : AnyShapeStyle(Color.secondary))
                    .symbolEffect(.bounce, value: revealed)
                Text("\(streak)")
                    .font(.title2.weight(.bold))
                    .fontDesign(.rounded)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text(streak == 1 ? "Woche in Folge" : "Wochen in Folge")
                    .font(.subheadline)
                    .foregroundStyle(Color.secondary)
            }
            Spacer()
            Text("\(activeDays) aktive Tage")
                .font(.subheadline)
                .foregroundStyle(Color.secondary)
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    private var weekdayLabels: some View {
        let symbols = calendar.shortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        let ordered = Array(symbols[first...] + symbols[..<first])
        return VStack(alignment: .leading, spacing: gap) {
            ForEach(0..<7, id: \.self) { row in
                Text(row % 2 == 0 && row < 6 ? String(ordered[row].prefix(2)) : "")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
                    .frame(height: cell)
            }
        }
        .padding(.top, monthRowHeight + 4)
    }

    private func monthLabels(_ weeks: [[ActivityDay?]]) -> some View {
        let labels = weeks.indices.map { monthLabel(for: $0, in: weeks) }
        return HStack(spacing: gap) {
            ForEach(weeks.indices, id: \.self) { w in
                Color.clear
                    .frame(width: cell, height: monthRowHeight)
                    .overlay(alignment: .leading) {
                        if let label = labels[w] {
                            Text(label)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .fixedSize()
                        }
                    }
            }
        }
    }

    /// Monatsname über der Woche, die den 1. enthält. Die erste Spalte bekommt nur
    /// dann einen Namen, wenn der nächste Monatsname weit genug entfernt ist.
    private func monthLabel(for week: Int, in weeks: [[ActivityDay?]]) -> String? {
        func containsFirst(_ w: Int) -> Date? {
            weeks[w].compactMap { $0 }.first { calendar.component(.day, from: $0.date) == 1 }?.date
        }
        if let first = containsFirst(week) {
            return first.formatted(.dateTime.month(.abbreviated))
        }
        if week == 0, let start = weeks[0].compactMap({ $0 }).first {
            let upcoming = (1..<min(4, weeks.count)).contains { containsFirst($0) != nil }
            return upcoming ? nil : start.date.formatted(.dateTime.month(.abbreviated))
        }
        return nil
    }

    @ViewBuilder
    private func cellView(_ day: ActivityDay?) -> some View {
        if let day {
            DayCell(day: day, isSelected: selected?.date == day.date)
                .frame(width: cell, height: cell)
                .contentShape(.rect)
                .onTapGesture {
                    selected = selected?.date == day.date ? nil : day
                }
                .accessibilityElement()
                .accessibilityLabel(DateText.day(day.date))
                .accessibilityValue(detailText(day))
                .accessibilityAddTraits(.isButton)
        } else {
            Color.clear.frame(width: cell, height: cell)
        }
    }

    @ViewBuilder
    private var footer: some View {
        if let selected {
            // Eine Zeile, damit die Karte beim Antippen nicht springt.
            (Text(selected.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))
                .fontWeight(.semibold)
                .foregroundStyle(Color.primary)
             + Text("  ") + Text(detailText(selected)))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        } else {
            HStack(spacing: 16) {
                legendItem("Kraft", color: ActivityColors.strength)
                legendItem("Laufen", color: ActivityColors.run)
                HStack(spacing: 6) {
                    DayCell(day: ActivityDay(date: .distantPast, strengthSets: 30, runMeters: 10_000), isSelected: false)
                        .frame(width: 10, height: 10)
                    Text("Beides")
                }
                Spacer()
            }
        }
    }

    private func legendItem(_ title: String, color: Color) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                .fill(color)
                .frame(width: 10, height: 10)
            Text(title)
        }
    }

    private func detailText(_ day: ActivityDay) -> String {
        var parts: [String] = []
        if day.strengthSets > 0 {
            parts.append(day.strengthSets == 1 ? "1 Satz Krafttraining" : "\(day.strengthSets) Sätze Krafttraining")
        }
        if day.runMeters > 0 {
            parts.append("\(RunMath.formatKilometers(day.runMeters)) km gelaufen")
        }
        return parts.isEmpty ? "Kein Training" : parts.joined(separator: " · ")
    }
}

private struct DayCell: View {
    let day: ActivityDay
    let isSelected: Bool

    private static let opacities: [Double] = [0, 0.35, 0.55, 0.78, 1]

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 3.5, style: .continuous)
        let strength = ActivityColors.strength.opacity(Self.opacities[ActivityHeatmap.strengthLevel(sets: day.strengthSets)])
        let run = ActivityColors.run.opacity(Self.opacities[ActivityHeatmap.runLevel(meters: day.runMeters)])

        Group {
            switch day.kind {
            case .none:
                shape.fill(Color(.quaternarySystemFill))
            case .strength:
                shape.fill(strength)
            case .run:
                shape.fill(run)
            case .both:
                // Kraft und Laufen an einem Tag: der Markenverlauf von Blau zu Grün.
                shape.fill(LinearGradient(colors: [strength, run], startPoint: .topLeading, endPoint: .bottomTrailing))
            }
        }
        .overlay {
            if isSelected {
                shape.strokeBorder(Color.primary, lineWidth: 1.5)
            }
        }
    }
}
