import ActivityKit
import Foundation

/// Live Activity während eines Laufs: Zeit, Distanz und Pace auf dem Sperrbildschirm.
struct RunActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// Startpunkt für die laufende Uhr (jetzt minus Bewegungszeit).
        var timerStart: Date
        /// Bewegungszeit beim Pausieren, sonst `nil`.
        var pausedElapsed: TimeInterval?
        /// Meter.
        var distance: Double
        /// Durchschnittspace in Sekunden pro km.
        var averagePace: TimeInterval?
    }
}
