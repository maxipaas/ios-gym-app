import Foundation
import ActivityKit

/// Daten der Pausen-Live-Activity. Wird von App und Widget-Erweiterung gemeinsam genutzt.
struct RestTimerAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var startDate: Date
        var endDate: Date
    }

    var exerciseName: String
}
