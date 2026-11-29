import Foundation
import Testing
@testable import IronmileCore

private let day: TimeInterval = 86_400
private let start = Date(timeIntervalSince1970: 1_750_000_000)

private func session(_ dayOffset: Double, _ sets: [(Double, Int)]) -> SessionSample {
    SessionSample(
        date: start.addingTimeInterval(dayOffset * day),
        sets: sets.map { SetSample(weight: $0.0, reps: $0.1) }
    )
}

@Suite("OneRepMax")
struct OneRepMaxTests {
    @Test func epleyMatchesFormula() {
        #expect(OneRepMax.epley(weight: 100, reps: 1) == 100)
        #expect(abs(OneRepMax.epley(weight: 100, reps: 5)! - 116.6667) < 0.001)
    }

    @Test func rejectsTooManyRepsAndInvalidInput() {
        #expect(OneRepMax.epley(weight: 50, reps: 13) == nil)
        #expect(OneRepMax.epley(weight: 0, reps: 5) == nil)
        #expect(OneRepMax.epley(weight: 50, reps: 0) == nil)
    }

    @Test func ignoresWarmups() {
        let sets = [SetSample(weight: 140, reps: 3, kind: .warmup), SetSample(weight: 100, reps: 5)]
        #expect(abs(OneRepMax.best(of: sets)! - 116.6667) < 0.001)
    }

    @Test func inverseRoundTrips() {
        let oneRM = OneRepMax.epley(weight: 80, reps: 8)!
        #expect(abs(OneRepMax.weight(forReps: 8, oneRepMax: oneRM) - 80) < 0.0001)
    }
}

@Suite("StrengthForecast")
struct ForecastTests {
    @Test func needsFourSessions() {
        let history = (0..<3).map { DatedValue(date: start.addingTimeInterval(Double($0) * 7 * day), value: 100) }
        #expect(StrengthForecast.make(history: history) == nil)
    }

    @Test func steadyGainIsRising() throws {
        // +1 kg pro Woche, 8 Wochen
        let history = (0..<8).map { DatedValue(date: start.addingTimeInterval(Double($0) * 7 * day), value: 100 + Double($0)) }
        let forecast = try #require(StrengthForecast.make(history: history))
        #expect(forecast.trend == .rising)
        #expect(abs(forecast.currentEstimate - 107) < 0.01)
        #expect(abs(forecast.weeklyChange - 1) < 0.01)
        let in4 = try #require(forecast.projections.first { $0.weeksAhead == 4 })
        #expect(abs(in4.value - 111) < 0.05)
        #expect(in4.low < in4.value && in4.high > in4.value)
    }

    @Test func gainIsCapped() throws {
        // +10 kg pro Woche ist unrealistisch → max. 1,5 %/Woche
        let history = (0..<5).map { DatedValue(date: start.addingTimeInterval(Double($0) * 7 * day), value: 100 + 10 * Double($0)) }
        let forecast = try #require(StrengthForecast.make(history: history))
        #expect(abs(forecast.weeklyChangePercent - 1.5) < 0.01)
    }

    @Test func flatHistoryIsStagnating() throws {
        let values = [100.0, 101, 99, 100, 100.5, 99.5]
        let history = values.enumerated().map { DatedValue(date: start.addingTimeInterval(Double($0.offset) * 7 * day), value: $0.element) }
        let forecast = try #require(StrengthForecast.make(history: history))
        #expect(forecast.trend == .stagnating)
    }

    @Test func ignoresDataOlderThanTwelveWeeks() throws {
        var history = (0..<4).map { DatedValue(date: start.addingTimeInterval(Double($0) * day), value: 50) }
        history += (0..<4).map { DatedValue(date: start.addingTimeInterval((200 + Double($0) * 7) * day), value: 100) }
        let forecast = try #require(StrengthForecast.make(history: history))
        #expect(forecast.sampleCount == 4)
        #expect(abs(forecast.currentEstimate - 100) < 0.01)
    }
}

@Suite("PRDetector")
struct PRTests {
    @Test func noRecordsWithoutHistory() {
        #expect(PRDetector.newRecords(for: SetSample(weight: 100, reps: 5), previous: []).isEmpty)
    }

    @Test func detectsHeavierWeight() {
        let kinds = PRDetector.newRecords(for: SetSample(weight: 105, reps: 3), previous: [SetSample(weight: 100, reps: 5)])
        #expect(kinds.contains(.heaviestWeight))
        #expect(!kinds.contains(.bestOneRepMax)) // 105×3 = 115,5 < 100×5 = 116,7
    }

    @Test func detectsMoreRepsAtSameWeight() {
        let kinds = PRDetector.newRecords(for: SetSample(weight: 100, reps: 6), previous: [SetSample(weight: 100, reps: 5)])
        #expect(Set(kinds) == [.bestOneRepMax, .bestSetVolume, .mostRepsAtWeight])
    }

    @Test func warmupIsNeverARecord() {
        let kinds = PRDetector.newRecords(for: SetSample(weight: 200, reps: 1, kind: .warmup), previous: [SetSample(weight: 100, reps: 5)])
        #expect(kinds.isEmpty)
    }

    @Test func summarizesRecords() {
        let records = PRDetector.records(from: [session(0, [(100, 5)]), session(7, [(110, 1), (90, 10)])])
        #expect(records.heaviest?.set.weight == 110)
        #expect(records.bestVolume?.set.weight == 90)
        #expect(records.bestOneRepMax?.set.weight == 90) // 90×10 = 120
    }
}

@Suite("ProgressionCoach")
struct CoachTests {
    let range = RepRange(lower: 6, upper: 10)

    @Test func increasesWhenAllSetsHitTop() throws {
        let s = try #require(ProgressionCoach.suggest(history: [session(0, [(80, 10), (80, 10), (80, 10)])], repRange: range, increment: 2.5))
        #expect(s.action == .increase)
        #expect(s.weight == 82.5)
        #expect(s.targetReps == 6)
        #expect(s.sets == 3)
    }

    @Test func holdsAndAddsRep() throws {
        let s = try #require(ProgressionCoach.suggest(history: [session(0, [(80, 9), (80, 8), (80, 7)])], repRange: range, increment: 2.5))
        #expect(s.action == .hold)
        #expect(s.weight == 80)
        #expect(s.targetReps == 8)
    }

    @Test func rirZeroBlocksIncrease() throws {
        let sets = [SetSample(weight: 80, reps: 10, rir: 0)]
        let s = try #require(ProgressionCoach.suggest(history: [SessionSample(date: start, sets: sets)], repRange: range, increment: 2.5))
        #expect(s.action == .hold)
    }

    @Test func deloadsAfterStagnation() throws {
        let history = [
            session(0, [(100, 8)]),
            session(3, [(100, 7)]),
            session(7, [(100, 7)]),
            session(10, [(100, 6)]),
        ]
        let s = try #require(ProgressionCoach.suggest(history: history, repRange: range, increment: 2.5))
        #expect(s.action == .deload)
        #expect(s.weight == 90)
    }

    @Test func returnsAfterDeload() throws {
        let history = [
            session(0, [(100, 8)]),
            session(3, [(100, 7)]),
            session(7, [(100, 7)]),
            session(10, [(100, 6)]),
            session(14, [(90, 8)]),
        ]
        let s = try #require(ProgressionCoach.suggest(history: history, repRange: range, increment: 2.5))
        #expect(s.action == .returnFromDeload)
        #expect(s.weight == 100)
    }

    @Test func bodyweightOnlyAddsReps() throws {
        let s = try #require(ProgressionCoach.suggest(history: [session(0, [(0, 12), (0, 10)])], repRange: range, increment: 2.5))
        #expect(s.weight == 0)
        #expect(s.targetReps == 11)
    }

    @Test func noHistoryNoSuggestion() {
        #expect(ProgressionCoach.suggest(history: [], repRange: range, increment: 2.5) == nil)
    }
}
