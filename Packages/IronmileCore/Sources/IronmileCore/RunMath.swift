import Foundation

/// Ein GPS-Punkt, unabhängig von CoreLocation.
public struct LocationSample: Codable, Hashable, Sendable {
    public var latitude: Double
    public var longitude: Double
    public var altitude: Double?
    public var timestamp: Date
    public var horizontalAccuracy: Double
    /// Erster Punkt nach einer Pause: Strecke und Zeit davor zählen nicht.
    public var segmentStart: Bool?

    public init(latitude: Double, longitude: Double, altitude: Double? = nil, timestamp: Date, horizontalAccuracy: Double = 5, segmentStart: Bool? = nil) {
        self.latitude = latitude
        self.longitude = longitude
        self.altitude = altitude
        self.timestamp = timestamp
        self.horizontalAccuracy = horizontalAccuracy
        self.segmentStart = segmentStart
    }

    public var startsSegment: Bool { segmentStart == true }
}

/// Kumulierte Distanz (m) und Bewegungszeit (s, ohne Pausen).
public struct TrackPoint: Hashable, Sendable {
    public var distance: Double
    public var elapsed: TimeInterval

    public init(distance: Double, elapsed: TimeInterval) {
        self.distance = distance
        self.elapsed = elapsed
    }
}

public enum RunMath {
    public static let earthRadius = 6_371_000.0
    public static let maxAccuracy = 20.0
    /// 12 m/s ≈ 43 km/h: schneller ist beim Laufen ein GPS-Sprung.
    public static let maxSpeed = 12.0

    /// Haversine-Distanz in Metern.
    public static func distance(_ a: LocationSample, _ b: LocationSample) -> Double {
        let lat1 = a.latitude * .pi / 180
        let lat2 = b.latitude * .pi / 180
        let dLat = lat2 - lat1
        let dLon = (b.longitude - a.longitude) * .pi / 180
        let h = sin(dLat / 2) * sin(dLat / 2) + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * earthRadius * asin(min(1, sqrt(h)))
    }

    /// Verwirft ungenaue Punkte und unrealistische Sprünge.
    public static func isAcceptable(_ sample: LocationSample, after previous: LocationSample?) -> Bool {
        guard sample.horizontalAccuracy >= 0, sample.horizontalAccuracy <= maxAccuracy else { return false }
        guard let previous else { return true }
        let dt = sample.timestamp.timeIntervalSince(previous.timestamp)
        guard dt > 0 else { return false }
        return distance(previous, sample) / dt <= maxSpeed
    }

    /// Sekunden pro Kilometer, `nil` unter 10 m.
    public static func pace(distance: Double, duration: TimeInterval) -> TimeInterval? {
        guard distance >= 10, duration > 0 else { return nil }
        return duration / (distance / 1000)
    }

    /// Zeit, zu der eine bestimmte Distanz erreicht wurde (linear interpoliert).
    public static func time(at target: Double, in track: [TrackPoint]) -> TimeInterval? {
        guard let first = track.first, let last = track.last, target <= last.distance else { return nil }
        if target <= first.distance { return first.elapsed }
        for j in 1..<track.count where track[j].distance >= target {
            return interpolate(track[j - 1], track[j], at: target)
        }
        return nil
    }

    /// Dauer jedes vollen Kilometers (bzw. `splitDistance`).
    public static func splits(track: [TrackPoint], splitDistance: Double = 1000) -> [TimeInterval] {
        guard let total = track.last?.distance, splitDistance > 0 else { return [] }
        let count = Int(total / splitDistance)
        guard count > 0 else { return [] }
        var result: [TimeInterval] = []
        var previous = track.first?.elapsed ?? 0
        for k in 1...count {
            guard let t = time(at: Double(k) * splitDistance, in: track) else { break }
            result.append(t - previous)
            previous = t
        }
        return result
    }

    /// Schnellste Zeit für eine Teilstrecke (z. B. beste 5 km innerhalb eines Laufs).
    public static func fastestSegment(_ length: Double, in track: [TrackPoint]) -> TimeInterval? {
        guard length > 0, track.count >= 2 else { return nil }
        var best: TimeInterval?
        var j = 1
        for i in 0..<track.count {
            let target = track[i].distance + length
            if j <= i { j = i + 1 }
            while j < track.count, track[j].distance < target { j += 1 }
            if j >= track.count { break }
            let t = interpolate(track[j - 1], track[j], at: target) - track[i].elapsed
            if best == nil || t < best! { best = t }
        }
        return best
    }

    /// Aktuelle Pace über die letzten `window` Sekunden.
    public static func rollingPace(track: [TrackPoint], window: TimeInterval = 30) -> TimeInterval? {
        guard let last = track.last else { return nil }
        let start = track.last { last.elapsed - $0.elapsed >= window } ?? track.first!
        return pace(distance: last.distance - start.distance, duration: last.elapsed - start.elapsed)
    }

    /// Höhenmeter bergauf mit Hysterese gegen GPS-Rauschen.
    public static func elevationGain(_ altitudes: [Double], threshold: Double = 3) -> Double {
        guard var reference = altitudes.first else { return 0 }
        var gain = 0.0
        for altitude in altitudes.dropFirst() {
            if altitude > reference + threshold {
                gain += altitude - reference
                reference = altitude
            } else if altitude < reference - threshold {
                reference = altitude
            }
        }
        return gain
    }

    /// "5:23" (min/km) oder "–:––".
    public static func formatPace(_ secondsPerKm: TimeInterval?) -> String {
        guard let s = secondsPerKm, s.isFinite, s > 0, s < 60 * 60 else { return "–:––" }
        let total = Int(s.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    /// "32:10" oder "1:02:03".
    public static func formatDuration(_ t: TimeInterval) -> String {
        let total = max(0, Int(t.rounded()))
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }

    /// "5,24" km
    public static func formatKilometers(_ meters: Double) -> String {
        String(format: "%.2f", meters / 1000).replacingOccurrences(of: ".", with: ",")
    }

    private static func interpolate(_ a: TrackPoint, _ b: TrackPoint, at target: Double) -> TimeInterval {
        let span = b.distance - a.distance
        guard span > 0 else { return b.elapsed }
        let fraction = (target - a.distance) / span
        return a.elapsed + fraction * (b.elapsed - a.elapsed)
    }
}
