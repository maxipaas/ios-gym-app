import Foundation

public enum RecordKind: String, Codable, CaseIterable, Sendable {
    case heaviestWeight
    case bestOneRepMax
    case bestSetVolume
    case mostRepsAtWeight

    public var displayName: String {
        switch self {
        case .heaviestWeight: "Schwerstes Gewicht"
        case .bestOneRepMax: "Bestes 1RM"
        case .bestSetVolume: "Bestes Satzvolumen"
        case .mostRepsAtWeight: "Meiste Wiederholungen"
        }
    }
}

public struct DatedSet: Hashable, Sendable {
    public var date: Date
    public var set: SetSample

    public init(date: Date, set: SetSample) {
        self.date = date
        self.set = set
    }
}

public struct PersonalRecords: Sendable {
    public var heaviest: DatedSet?
    public var bestOneRepMax: DatedSet?
    public var bestOneRepMaxValue: Double?
    public var bestVolume: DatedSet?

    public var isEmpty: Bool { heaviest == nil && bestOneRepMax == nil && bestVolume == nil }
}

public enum PRDetector {
    private static let epsilon = 0.001

    /// Welche Rekorde bricht `candidate` gegenüber allen bisherigen Sätzen?
    /// Ohne Vorgeschichte gibt es keine Rekorde (der erste Satz ist kein "PR").
    public static func newRecords(for candidate: SetSample, previous: [SetSample]) -> [RecordKind] {
        guard candidate.isWorking else { return [] }
        let prev = previous.filter(\.isWorking)
        guard !prev.isEmpty else { return [] }

        var kinds: [RecordKind] = []

        if let maxWeight = prev.map(\.weight).max(), candidate.weight > maxWeight + epsilon {
            kinds.append(.heaviestWeight)
        }

        if let estimate = OneRepMax.estimate(candidate) {
            let prevBest = prev.compactMap(OneRepMax.estimate).max() ?? 0
            if estimate > prevBest + epsilon {
                kinds.append(.bestOneRepMax)
            }
        }

        if let maxVolume = prev.map(\.volume).max(), candidate.volume > maxVolume + epsilon {
            kinds.append(.bestSetVolume)
        }

        let atOrAbove = prev.filter { $0.weight >= candidate.weight - epsilon }
        if let maxReps = atOrAbove.map(\.reps).max(), candidate.reps > maxReps {
            kinds.append(.mostRepsAtWeight)
        }

        return kinds
    }

    public static func records(from sessions: [SessionSample]) -> PersonalRecords {
        var result = PersonalRecords()
        for session in sessions.sorted(by: { $0.date < $1.date }) {
            for set in session.workingSets {
                let dated = DatedSet(date: session.date, set: set)
                if set.weight > (result.heaviest?.set.weight ?? -1) {
                    result.heaviest = dated
                }
                if let estimate = OneRepMax.estimate(set), estimate > (result.bestOneRepMaxValue ?? 0) {
                    result.bestOneRepMax = dated
                    result.bestOneRepMaxValue = estimate
                }
                if set.volume > (result.bestVolume?.set.volume ?? -1) {
                    result.bestVolume = dated
                }
            }
        }
        return result
    }
}
