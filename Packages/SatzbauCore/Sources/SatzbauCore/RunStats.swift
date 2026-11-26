import Foundation

/// Ein Stück der Route mit eigener Pace, zum Einfärben der Karte.
public struct RouteChunk: Hashable, Sendable {
    public var points: [LocationSample]
    public var pace: TimeInterval?
}

/// Bestzeit über eine Standarddistanz.
public struct BestEffort: Hashable, Sendable, Identifiable {
    public var distance: Double
    public var time: TimeInterval
    public var date: Date

    public var id: Double { distance }

    public var name: String { BestEffort.name(for: distance) }

    public static let standardDistances: [Double] = [1000, 5000, 10000, 21097.5]

    public static func name(for distance: Double) -> String {
        switch distance {
        case 21097.5: "Halbmarathon"
        case 42195: "Marathon"
        default: "\(Int(distance / 1000)) km"
        }
    }
}

/// Zusammenfassung eines Laufs in Kurzform.
public struct RunSample: Hashable, Sendable {
    public var date: Date
    public var distance: Double
    public var duration: TimeInterval
    public var route: [LocationSample]

    public init(date: Date, distance: Double, duration: TimeInterval, route: [LocationSample] = []) {
        self.date = date
        self.distance = distance
        self.duration = duration
        self.route = route
    }
}

public struct WeekDistance: Hashable, Sendable, Identifiable {
    public var weekStart: Date
    public var distance: Double
    public var runs: Int

    public var id: Date { weekStart }
}

extension RunMath {
    /// Kumulierte Distanz und Bewegungszeit aus der Route. Pausen (Segmentanfänge)
    /// zählen weder als Strecke noch als Zeit.
    public static func track(from samples: [LocationSample]) -> [TrackPoint] {
        guard let first = samples.first else { return [] }
        var result = [TrackPoint(distance: 0, elapsed: 0)]
        result.reserveCapacity(samples.count)
        var previous = first
        var distance = 0.0
        var elapsed = 0.0
        for sample in samples.dropFirst() {
            if !sample.startsSegment {
                distance += self.distance(previous, sample)
                elapsed += max(0, sample.timestamp.timeIntervalSince(previous.timestamp))
            }
            result.append(TrackPoint(distance: distance, elapsed: elapsed))
            previous = sample
        }
        return result
    }

    /// Teilt die Route in Stücke von etwa `length` Metern, jeweils mit eigener Pace.
    /// Pausen beginnen immer ein neues Stück.
    public static func chunks(_ samples: [LocationSample], length: Double = 100) -> [RouteChunk] {
        let track = track(from: samples)
        guard samples.count >= 2 else { return [] }
        var chunks: [RouteChunk] = []
        var startIndex = 0
        for i in 1..<samples.count {
            let breaks = samples[i].startsSegment
            let reached = track[i].distance - track[startIndex].distance >= length
            let isLast = i == samples.count - 1
            guard breaks || reached || isLast else { continue }
            let end = breaks ? i - 1 : i
            if end > startIndex {
                let pace = pace(distance: track[end].distance - track[startIndex].distance,
                                duration: track[end].elapsed - track[startIndex].elapsed)
                chunks.append(RouteChunk(points: Array(samples[startIndex...end]), pace: pace))
            }
            startIndex = breaks ? i : end
        }
        return chunks
    }

    /// Schnellste Zeiten über Standarddistanzen in einem Lauf.
    public static func bestEfforts(in samples: [LocationSample], date: Date, distances: [Double] = BestEffort.standardDistances) -> [BestEffort] {
        let track = track(from: samples)
        return distances.compactMap { distance in
            fastestSegment(distance, in: track).map { BestEffort(distance: distance, time: $0, date: date) }
        }
    }

    /// Persönliche Bestzeiten über alle Läufe. Läufe ohne Route zählen mit ihrer
    /// Gesamtzeit, wenn sie die Distanz ziemlich genau getroffen haben (±2 %).
    public static func personalBests(_ runs: [RunSample], distances: [Double] = BestEffort.standardDistances) -> [BestEffort] {
        var best: [Double: BestEffort] = [:]
        for run in runs {
            var efforts = bestEfforts(in: run.route, date: run.date, distances: distances)
            if run.route.count < 2 {
                efforts = distances
                    .filter { abs(run.distance - $0) <= $0 * 0.02 && run.duration > 0 }
                    .map { BestEffort(distance: $0, time: run.duration * $0 / run.distance, date: run.date) }
            }
            for effort in efforts where effort.time < (best[effort.distance]?.time ?? .infinity) {
                best[effort.distance] = effort
            }
        }
        return distances.compactMap { best[$0] }
    }

    /// Kilometer pro Kalenderwoche (Mo–So), älteste zuerst, inklusive leerer Wochen.
    public static func weeklyDistance(_ runs: [RunSample], weeks: Int, endingAt now: Date, calendar: Calendar = .current) -> [WeekDistance] {
        let totals = TrainingStats.weeklyTotals(
            runs.map { WorkoutSummarySample(date: $0.date, workingSets: 0, volume: $0.distance) },
            weeks: weeks, endingAt: now, calendar: calendar
        )
        return totals.map { WeekDistance(weekStart: $0.weekStart, distance: $0.volume, runs: $0.workouts) }
    }
}
