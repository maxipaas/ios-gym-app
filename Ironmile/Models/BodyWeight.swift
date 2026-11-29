import Foundation
import SwiftData
import IronmileCore

/// Eine Messung auf der Waage.
@Model
final class BodyWeightEntry {
    var id: UUID = UUID()
    var date: Date = Date()
    var weight: Double = 0

    init(date: Date = Date(), weight: Double) {
        self.date = date
        self.weight = weight
    }

    var sample: DatedValue { DatedValue(date: date, value: weight) }
}
