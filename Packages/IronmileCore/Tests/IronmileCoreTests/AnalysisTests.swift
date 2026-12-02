import Foundation
import Testing
@testable import IronmileCore

private let day = 86_400.0
private let start = Date(timeIntervalSince1970: 1_750_000_000)

@Suite("WeightTrend")
struct WeightTrendTests {
    @Test func firstPointIsItsOwnTrend() {
        let points = WeightTrend.points([DatedValue(date: start, value: 80)])
        #expect(points.count == 1)
        #expect(points[0].trend == 80)
    }

    @Test func trendDampensSingleSpike() {
        let entries = (0..<10).map { DatedValue(date: start.addingTimeInterval(Double($0) * day), value: $0 == 9 ? 82 : 80) }
        let last = WeightTrend.points(entries).last!
        #expect(last.weight == 82)
        #expect(last.trend > 80 && last.trend < 80.3)
    }

    @Test func steadyLossGivesNegativeWeeklyRate() {
        // 0,5 kg pro Woche runter, täglich gewogen
        let entries = (0..<35).map { DatedValue(date: start.addingTimeInterval(Double($0) * day), value: 85 - Double($0) * 0.5 / 7) }
        let summary = WeightTrend.summary(entries)!
        #expect(abs(summary.weeklyRate! + 0.5) < 0.01)
        #expect(abs(summary.dailyEnergyBalance! + 550) < 10)
        #expect(summary.change30Days! < 0)
    }

    @Test func tooFewPointsHaveNoRate() {
        let entries = [DatedValue(date: start, value: 80), DatedValue(date: start.addingTimeInterval(day), value: 79.8)]
        #expect(WeightTrend.weeklyRate(WeightTrend.points(entries)) == nil)
        #expect(WeightTrend.summary([]) == nil)
    }

    @Test func outOfOrderInputIsSorted() {
        let entries = [DatedValue(date: start.addingTimeInterval(2 * day), value: 79), DatedValue(date: start, value: 81)]
        let points = WeightTrend.points(entries)
        #expect(points.first?.weight == 81)
    }
}

@Suite("CalorieCalculator")
struct CalorieTests {
    @Test func mifflinStJeor() {
        #expect(CalorieCalculator.bmr(sex: .male, weight: 80, heightCm: 180, age: 30) == 1780)
        #expect(CalorieCalculator.bmr(sex: .female, weight: 60, heightCm: 165, age: 30) == 1320.25)
    }

    @Test func deficitAndMacros() {
        let input = CalorieInput(sex: .male, weight: 80, heightCm: 180, age: 30, activity: .moderate, weeklyChange: -0.5)
        let result = CalorieCalculator.calculate(input)
        #expect(abs(result.maintenance - 2759) < 1)
        #expect(abs(result.adjustment + 550) < 0.01)
        #expect(abs(result.target - 2209) < 1)
        #expect(result.proteinGrams == 160)
        #expect(result.fatGrams >= 64)
        let energy = result.proteinGrams * 4 + result.fatGrams * 9 + result.carbGrams * 4
        #expect(abs(energy - result.target) < 1)
        #expect(!result.isBelowBMR)
    }

    @Test func aggressiveDeficitFlagsBelowBMR() {
        let input = CalorieInput(sex: .female, weight: 55, heightCm: 160, age: 40, activity: .sedentary, weeklyChange: -1)
        #expect(CalorieCalculator.calculate(input).isBelowBMR)
    }

    @Test func rounding() {
        #expect(CalorieCalculator.rounded(2208.6) == 2210)
    }
}

@Suite("TrainingStats")
struct TrainingStatsTests {
    var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return cal
    }

    @Test func weeklyTotalsIncludeEmptyWeeks() {
        let now = start
        let samples = [
            WorkoutSummarySample(date: now, workingSets: 15, volume: 5000),
            WorkoutSummarySample(date: now.addingTimeInterval(-14 * day), workingSets: 12, volume: 4000),
            WorkoutSummarySample(date: now.addingTimeInterval(-100 * day), workingSets: 9, volume: 1000),
        ]
        let weeks = TrainingStats.weeklyTotals(samples, weeks: 4, endingAt: now, calendar: calendar)
        #expect(weeks.count == 4)
        #expect(weeks.last?.workouts == 1)
        #expect(weeks.last?.volume == 5000)
        #expect(weeks[1].sets == 12)
        #expect(weeks[2].workouts == 0)
        #expect(weeks.map(\.workouts).reduce(0, +) == 2)
        #expect(calendar.component(.weekday, from: weeks[0].weekStart) == 2)
    }
}

@Suite("RecordTimeline")
struct RecordTimelineTests {
    @Test func firstSessionSetsBaseline() {
        let sessions = [
            SessionSample(date: start, sets: [SetSample(weight: 80, reps: 8)]),
            SessionSample(date: start.addingTimeInterval(7 * day), sets: [SetSample(weight: 80, reps: 8)]),
            SessionSample(date: start.addingTimeInterval(14 * day), sets: [
                SetSample(weight: 82.5, reps: 6), SetSample(weight: 80, reps: 10),
            ]),
        ]
        let events = PRDetector.timeline(sessions)
        #expect(events.count == 1)
        #expect(events[0].kinds.contains(.heaviestWeight))
        #expect(events[0].kinds.first == .bestOneRepMax)
        // 80 × 10 hat das höhere e1RM (106,7) als 82,5 × 6 (99)
        #expect(events[0].set.weight == 80)
    }

    @Test func warmupsNeverCount() {
        let sessions = [
            SessionSample(date: start, sets: [SetSample(weight: 80, reps: 8)]),
            SessionSample(date: start.addingTimeInterval(day), sets: [SetSample(weight: 100, reps: 5, kind: .warmup)]),
        ]
        #expect(PRDetector.timeline(sessions).isEmpty)
    }
}

@Suite("Geführter Kalorienrechner")
struct EnergyProfileTests {
    private func profile(bodyFat: Double? = nil, sessions: Int = 0, km: Double = 0, change: Double = 0) -> EnergyProfile {
        EnergyProfile(
            sex: .male, age: 30, heightCm: 180, weight: 80, bodyFatPercent: bodyFat,
            daily: .desk, strengthSessionsPerWeek: sessions, strengthMinutesPerSession: 60,
            runKmPerWeek: km, weeklyChange: change
        )
    }

    @Test func withoutSportMatchesDeskPAL() {
        let breakdown = CalorieCalculator.calculate(profile())
        #expect(breakdown.bmr == 1780)
        #expect(abs(breakdown.maintenance - 1780 * 1.2) < 0.01)
        #expect(breakdown.training == 0)
        #expect(!breakdown.usesLeanMass)
    }

    @Test func trainingAddsPerDay() {
        let breakdown = CalorieCalculator.calculate(profile(sessions: 4, km: 21))
        // 4 h × 4 MET × 80 kg / 7 und 21 km × 0,9 × 80 kg / 7
        #expect(abs(breakdown.strength - 182.86) < 0.01)
        #expect(abs(breakdown.running - 216) < 0.01)
        #expect(abs(breakdown.result.maintenance - breakdown.maintenance) < 0.01)
    }

    @Test func bodyFatUsesKatchMcArdle() {
        let breakdown = CalorieCalculator.calculate(profile(bodyFat: 15))
        #expect(breakdown.usesLeanMass)
        #expect(abs(breakdown.bmr - (370 + 21.6 * 68)) < 0.01)
    }

    @Test func goalShiftsTarget() {
        let breakdown = CalorieCalculator.calculate(profile(sessions: 3, change: -0.5))
        #expect(abs(breakdown.result.target - (breakdown.maintenance - 550)) < 0.01)
    }
}
