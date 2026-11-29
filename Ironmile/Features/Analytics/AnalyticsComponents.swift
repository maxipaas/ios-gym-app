import SwiftUI
import IronmileCore

/// Zeitraum für Diagramme.
enum ChartRange: String, CaseIterable, Identifiable {
    case month = "1M"
    case quarter = "3M"
    case year = "1J"
    case all = "Alle"

    var id: String { rawValue }

    var start: Date? {
        let calendar = Calendar.current
        let now = Date()
        switch self {
        case .month: return calendar.date(byAdding: .month, value: -1, to: now)
        case .quarter: return calendar.date(byAdding: .month, value: -3, to: now)
        case .year: return calendar.date(byAdding: .year, value: -1, to: now)
        case .all: return nil
        }
    }

    func contains(_ date: Date) -> Bool {
        start.map { date >= $0 } ?? true
    }
}

enum NumberText {
    /// "+0,4" / "−1,1" mit echtem Minuszeichen.
    static func signed(_ value: Double, digits: Int = 1) -> String {
        let text = abs(value).formatted(.number.precision(.fractionLength(digits)))
        if abs(value) < 0.5 * pow(10, -Double(digits)) { return text }
        return (value < 0 ? "−" : "+") + text
    }

    static func kcal(_ value: Double) -> String {
        CalorieCalculator.rounded(value).formatted()
    }

    static func oneDecimal(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1)))
    }
}

/// Kleines Etikett für den Krafttrend: steigend, stagniert, fallend.
struct TrendBadge: View {
    let forecast: StrengthForecast?

    var body: some View {
        if let forecast {
            let style = Self.style(for: forecast.trend)
            HStack(spacing: 3) {
                Image(systemName: style.icon)
                Text(forecast.trend == .stagnating ? "stabil" : "\(NumberText.signed(forecast.weeklyChangePercent)) %/Wo.")
            }
            .font(.caption.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(style.color)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(style.color.opacity(0.12), in: .capsule)
            .accessibilityLabel("Trend \(forecast.trend.displayName)")
        }
    }

    static func style(for trend: StrengthTrend) -> (icon: String, color: Color) {
        switch trend {
        case .rising: ("arrow.up.right", .green)
        case .stagnating: ("arrow.right", .secondary)
        case .falling: ("arrow.down.right", .orange)
        }
    }
}

/// Großer Wert mit Beschriftung, z. B. oben in Detailansichten.
struct HeadlineValue: View {
    let value: String
    let unit: String
    let caption: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(caption)
                .font(.subheadline)
                .foregroundStyle(Color.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value)
                    .font(.system(size: 40, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                Text(unit)
                    .font(.title3)
                    .foregroundStyle(Color.secondary)
            }
        }
    }
}

/// Y-Achse, die nicht bei 0 beginnt, damit Veränderungen sichtbar sind.
func paddedDomain(_ values: [Double], minimumSpan: Double = 2) -> ClosedRange<Double> {
    guard let low = values.min(), let high = values.max() else { return 0...1 }
    let span = max(high - low, minimumSpan)
    let pad = span * 0.15
    let mid = (low + high) / 2
    return (mid - span / 2 - pad)...(mid + span / 2 + pad)
}
