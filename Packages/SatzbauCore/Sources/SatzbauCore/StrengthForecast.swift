import Foundation

public enum StrengthTrend: String, Sendable {
    case rising
    case stagnating
    case falling

    public var displayName: String {
        switch self {
        case .rising: "steigend"
        case .stagnating: "stagniert"
        case .falling: "fallend"
        }
    }
}

public struct ForecastPoint: Hashable, Sendable {
    public var weeksAhead: Int
    public var date: Date
    public var value: Double
    public var low: Double
    public var high: Double

    public init(weeksAhead: Int, date: Date, value: Double, low: Double, high: Double) {
        self.weeksAhead = weeksAhead
        self.date = date
        self.value = value
        self.low = low
        self.high = high
    }
}

/// Kraftprognose aus der e1RM-Historie einer Übung.
///
/// Gewichtete lineare Regression über die letzten 12 Wochen (neuere Trainings zählen
/// stärker, Halbwertszeit 4 Wochen). Der Zuwachs wird auf ±1,5 % pro Woche gedeckelt,
/// das Unsicherheitsband wächst mit dem Prognosehorizont.
public struct StrengthForecast: Sendable {
    public var currentEstimate: Double
    public var weeklyChange: Double
    public var trend: StrengthTrend
    public var projections: [ForecastPoint]
    public var sampleCount: Int

    public var weeklyChangePercent: Double {
        currentEstimate > 0 ? weeklyChange / currentEstimate * 100 : 0
    }

    public static let minimumSessions = 4
    public static let lookbackWeeks = 12.0
    public static let maxWeeklyChangeFraction = 0.015
    public static let halfLifeDays = 28.0
    /// Unter 0,25 % pro Woche gilt eine Übung als stagnierend.
    public static let stagnationThreshold = 0.0025

    public static func make(
        history: [DatedValue],
        horizons: [Int] = [4, 8, 12],
        now: Date? = nil
    ) -> StrengthForecast? {
        let sorted = history.filter { $0.value > 0 }.sorted { $0.date < $1.date }
        guard let last = sorted.last else { return nil }

        let day = 86_400.0
        let cutoff = last.date.addingTimeInterval(-lookbackWeeks * 7 * day)
        let window = sorted.filter { $0.date >= cutoff }
        guard window.count >= minimumSessions else { return nil }

        // x = Tage relativ zum letzten Training (≤ 0)
        let xs = window.map { $0.date.timeIntervalSince(last.date) / day }
        let ys = window.map(\.value)
        let ws = xs.map { pow(0.5, -$0 / halfLifeDays) }

        let sw = ws.reduce(0, +)
        let xbar = zip(ws, xs).map(*).reduce(0, +) / sw
        let ybar = zip(ws, ys).map(*).reduce(0, +) / sw

        var sxx = 0.0
        var sxy = 0.0
        for i in xs.indices {
            sxx += ws[i] * (xs[i] - xbar) * (xs[i] - xbar)
            sxy += ws[i] * (xs[i] - xbar) * (ys[i] - ybar)
        }
        let rawSlope = sxx > 0 ? sxy / sxx : 0 // pro Tag
        let intercept = ybar - rawSlope * xbar // Wert am letzten Trainingstag

        var ssr = 0.0
        for i in xs.indices {
            let residual = ys[i] - (intercept + rawSlope * xs[i])
            ssr += ws[i] * residual * residual
        }
        let sigma = sqrt(ssr / sw)

        // Standardfehler der Steigung mit effektiver Stichprobengröße
        let sumW2 = ws.map { $0 * $0 }.reduce(0, +)
        let nEff = sw * sw / sumW2
        let sxxNorm = sxx / sw * nEff
        let slopeSE = sxxNorm > 0 ? sigma / sqrt(sxxNorm) : .infinity

        let current = intercept
        let cap = current * maxWeeklyChangeFraction / 7
        let slope = min(max(rawSlope, -cap), cap)
        let weekly = slope * 7
        let fraction = current > 0 ? weekly / current : 0

        let trend: StrengthTrend
        if abs(fraction) < stagnationThreshold || abs(rawSlope) < slopeSE {
            trend = .stagnating
        } else {
            trend = rawSlope > 0 ? .rising : .falling
        }

        let anchor = max(now ?? last.date, last.date)
        let daysSinceLast = anchor.timeIntervalSince(last.date) / day
        let baseMargin = max(sigma, current * 0.01)

        let projections = horizons.map { weeks -> ForecastPoint in
            let days = daysSinceLast + Double(weeks) * 7
            let value = current + slope * days
            let margin = baseMargin * sqrt(1 + Double(weeks) / 4)
            return ForecastPoint(
                weeksAhead: weeks,
                date: anchor.addingTimeInterval(Double(weeks) * 7 * day),
                value: value,
                low: value - margin,
                high: value + margin
            )
        }

        return StrengthForecast(
            currentEstimate: current,
            weeklyChange: weekly,
            trend: trend,
            projections: projections,
            sampleCount: window.count
        )
    }
}
