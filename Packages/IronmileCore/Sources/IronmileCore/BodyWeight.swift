import Foundation

/// Eine Waage-Messung mit geglättetem Trendwert.
public struct WeightPoint: Hashable, Sendable {
    public var date: Date
    public var weight: Double
    public var trend: Double

    public init(date: Date, weight: Double, trend: Double) {
        self.date = date
        self.weight = weight
        self.trend = trend
    }
}

/// Zusammenfassung des Gewichtsverlaufs.
public struct WeightSummary: Sendable {
    /// Geglättetes aktuelles Gewicht (weniger Wasser-Schwankung als die letzte Messung).
    public var trend: Double
    public var latest: WeightPoint
    /// kg pro Woche, negativ = Abnahme. `nil` bei zu wenigen Messungen.
    public var weeklyRate: Double?
    /// Veränderung des Trends in den letzten 30 Tagen.
    public var change30Days: Double?

    /// Aus der Gewichtsveränderung abgeleitete Energiebilanz in kcal pro Tag.
    public var dailyEnergyBalance: Double? {
        weeklyRate.map { $0 * WeightTrend.kcalPerKg / 7 }
    }
}

/// Glättet Körpergewicht-Messungen, damit Tagesschwankungen (Wasser, Salz, Essen)
/// den Trend nicht verdecken. Exponentielle Glättung mit 10 % pro Tag,
/// angepasst an unregelmäßige Abstände zwischen den Messungen.
public enum WeightTrend {
    public static let dailySmoothing = 0.1
    /// Grobe Energiemenge in einem Kilogramm Körpergewicht.
    public static let kcalPerKg = 7700.0
    public static let rateWindowDays = 28.0

    public static func points(_ entries: [DatedValue]) -> [WeightPoint] {
        let sorted = entries.filter { $0.value > 0 }.sorted { $0.date < $1.date }
        var result: [WeightPoint] = []
        result.reserveCapacity(sorted.count)
        for entry in sorted {
            guard let previous = result.last else {
                result.append(WeightPoint(date: entry.date, weight: entry.value, trend: entry.value))
                continue
            }
            let days = max(entry.date.timeIntervalSince(previous.date) / 86_400, 0.25)
            let alpha = 1 - pow(1 - dailySmoothing, days)
            let trend = previous.trend + alpha * (entry.value - previous.trend)
            result.append(WeightPoint(date: entry.date, weight: entry.value, trend: trend))
        }
        return result
    }

    /// Veränderung in kg pro Woche über die letzten 4 Wochen (lineare Regression der Messungen).
    /// Braucht mindestens 3 Messungen, die mindestens 6 Tage auseinanderliegen.
    public static func weeklyRate(_ points: [WeightPoint], windowDays: Double = rateWindowDays) -> Double? {
        guard let last = points.last else { return nil }
        let window = points.filter { last.date.timeIntervalSince($0.date) <= windowDays * 86_400 }
        guard window.count >= 3, let first = window.first,
              last.date.timeIntervalSince(first.date) >= 6 * 86_400
        else { return nil }

        let xs = window.map { $0.date.timeIntervalSince(last.date) / 86_400 }
        let ys = window.map(\.weight)
        let n = Double(xs.count)
        let xbar = xs.reduce(0, +) / n
        let ybar = ys.reduce(0, +) / n
        var sxx = 0.0
        var sxy = 0.0
        for i in xs.indices {
            sxx += (xs[i] - xbar) * (xs[i] - xbar)
            sxy += (xs[i] - xbar) * (ys[i] - ybar)
        }
        guard sxx > 0 else { return nil }
        return sxy / sxx * 7
    }

    /// Trend jetzt minus Trend vor `days` Tagen (letzter Punkt an oder vor diesem Datum).
    public static func change(_ points: [WeightPoint], days: Double) -> Double? {
        guard let last = points.last else { return nil }
        let cutoff = last.date.addingTimeInterval(-days * 86_400)
        guard let earlier = points.last(where: { $0.date <= cutoff }) else { return nil }
        return last.trend - earlier.trend
    }

    public static func summary(_ entries: [DatedValue]) -> WeightSummary? {
        let points = points(entries)
        guard let latest = points.last else { return nil }
        return WeightSummary(
            trend: latest.trend,
            latest: latest,
            weeklyRate: weeklyRate(points),
            change30Days: change(points, days: 30)
        )
    }
}
