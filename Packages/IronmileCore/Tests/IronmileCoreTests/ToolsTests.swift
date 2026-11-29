import Foundation
import Testing
@testable import IronmileCore

@Suite("MuscleVolume")
struct MuscleVolumeTests {
    let now = Date(timeIntervalSince1970: 1_750_000_000)

    @Test func primaryCountsFullSecondaryHalf() {
        let work = [
            MuscleWork(primary: [.chest], secondary: [.triceps, .frontDelts], workingSets: 4, date: now),
            MuscleWork(primary: [.triceps], secondary: [], workingSets: 3, date: now),
        ]
        let sets = MuscleVolume.sets(from: work)
        #expect(sets[.chest] == 4)
        #expect(sets[.triceps] == 5)
        #expect(sets[.frontDelts] == 2)
        #expect(sets[.quads] == nil)
    }

    @Test func statusAgainstTarget() {
        #expect(MuscleVolume.status(sets: 6) == .below)
        #expect(MuscleVolume.status(sets: 12) == .within)
        #expect(MuscleVolume.status(sets: 25) == .above)
    }

    @Test func recoveryGrowsOverTime() {
        let work = [MuscleWork(primary: [.quads], secondary: [], workingSets: 8, date: now)]
        let fresh = MuscleVolume.recovery(work: work, now: now.addingTimeInterval(3600))
        let later = MuscleVolume.recovery(work: work, now: now.addingTimeInterval(80 * 3600))
        #expect(fresh[.quads]! < 0.1)
        #expect(later[.quads] == 1)
        #expect(fresh[.chest] == 1)
    }
}

@Suite("Rechner")
struct CalculatorTests {
    @Test func platesFor100kg() {
        let loadout = PlateCalculator.loadout(target: 100)
        #expect(loadout.perSide == [25, 15])
        #expect(loadout.remainder == 0)
    }

    @Test func platesWithRemainder() {
        let loadout = PlateCalculator.loadout(target: 101)
        #expect(loadout.achievedTotal == 100)
        #expect(abs(loadout.remainder - 1) < 0.0001)
    }

    @Test func platesBelowBar() {
        #expect(PlateCalculator.loadout(target: 20).perSide.isEmpty)
    }

    @Test func warmupRamp() {
        let ramp = WarmupCalculator.ramp(workingWeight: 100)
        #expect(ramp.map(\.weight) == [20, 40, 60, 80])
        #expect(ramp.map(\.reps) == [10, 8, 5, 3])
    }

    @Test func warmupSkipsDuplicates() {
        let ramp = WarmupCalculator.ramp(workingWeight: 40)
        #expect(ramp.map(\.weight) == [20, 25, 32.5])
    }

    @Test func kgFormat() {
        #expect(KgFormat.string(80) == "80")
        #expect(KgFormat.string(82.5) == "82,5")
        #expect(KgFormat.string(1.25) == "1,25")
        #expect(KgFormat.set(weight: 80, reps: 8) == "80 × 8")
        #expect(KgFormat.volume(12_540) == "12,5 t")
    }
}

@Suite("RunMath")
struct RunMathTests {
    let t0 = Date(timeIntervalSince1970: 1_750_000_000)

    @Test func haversineOneDegreeLatitude() {
        let a = LocationSample(latitude: 52, longitude: 13, timestamp: t0)
        let b = LocationSample(latitude: 53, longitude: 13, timestamp: t0)
        #expect(abs(RunMath.distance(a, b) - 111_195) < 50)
    }

    @Test func filterRejectsInaccurateAndJumps() {
        let a = LocationSample(latitude: 52, longitude: 13, timestamp: t0)
        let inaccurate = LocationSample(latitude: 52, longitude: 13, timestamp: t0.addingTimeInterval(1), horizontalAccuracy: 50)
        let jump = LocationSample(latitude: 52.01, longitude: 13, timestamp: t0.addingTimeInterval(1))
        let ok = LocationSample(latitude: 52.00003, longitude: 13, timestamp: t0.addingTimeInterval(1))
        #expect(RunMath.isAcceptable(a, after: nil))
        #expect(!RunMath.isAcceptable(inaccurate, after: a))
        #expect(!RunMath.isAcceptable(jump, after: a))
        #expect(RunMath.isAcceptable(ok, after: a))
    }

    @Test func paceAndFormatting() {
        #expect(RunMath.pace(distance: 1000, duration: 300) == 300)
        #expect(RunMath.pace(distance: 5, duration: 10) == nil)
        #expect(RunMath.formatPace(323) == "5:23")
        #expect(RunMath.formatPace(nil) == "–:––")
        #expect(RunMath.formatDuration(3723) == "1:02:03")
        #expect(RunMath.formatDuration(1930) == "32:10")
        #expect(RunMath.formatKilometers(5240) == "5,24")
    }

    /// Konstante 5:00 min/km für 3,5 km, ein Punkt alle 10 s
    private var steadyTrack: [TrackPoint] {
        (0...105).map { TrackPoint(distance: Double($0) * 1000 / 30, elapsed: Double($0) * 10) }
    }

    @Test func splitsAtConstantPace() {
        let splits = RunMath.splits(track: steadyTrack)
        #expect(splits.count == 3)
        for split in splits { #expect(abs(split - 300) < 0.001) }
    }

    @Test func fastestSegmentFindsQuickKilometer() {
        // 1. km in 6:00, 2. km in 4:00
        let track = [TrackPoint(distance: 0, elapsed: 0), TrackPoint(distance: 1000, elapsed: 360), TrackPoint(distance: 2000, elapsed: 600)]
        #expect(RunMath.fastestSegment(1000, in: track) == 240)
        #expect(RunMath.fastestSegment(5000, in: track) == nil)
    }

    @Test func rollingPaceUsesRecentWindow() throws {
        let pace = try #require(RunMath.rollingPace(track: steadyTrack))
        #expect(abs(pace - 300) < 0.001)
    }

    @Test func elevationIgnoresNoise() {
        #expect(RunMath.elevationGain([100, 101, 100, 102, 100, 101]) == 0)
        #expect(RunMath.elevationGain([100, 105, 103, 110]) == 10)
    }
}

@Suite("Backup")
struct BackupTests {
    private func sample() -> BackupFile {
        let exerciseID = UUID()
        let date = Date(timeIntervalSince1970: 1_750_000_000.25)
        return BackupFile(
            exportedAt: date,
            exercises: [ExerciseDTO(id: exerciseID, seedKey: "bench_press", name: "Bankdrücken; eng", primaryMuscles: ["chest"], secondaryMuscles: ["triceps"], equipment: "barbell", mechanic: "compound", tracking: "weightReps", defaultRestSeconds: 150, weightStep: 2.5, repRangeLower: 6, repRangeUpper: 10, isCustom: false, notes: "")],
            workouts: [WorkoutDTO(id: UUID(), title: "Push", startedAt: date, endedAt: date.addingTimeInterval(3600), notes: "", bodyweight: 82.5, planDayID: nil, entries: [
                EntryDTO(id: UUID(), order: 0, exerciseID: exerciseID, supersetGroup: nil, notes: "", sets: [
                    SetDTO(id: UUID(), order: 0, weight: 82.5, reps: 8, rir: 2, kind: "working", isCompleted: true, completedAt: date),
                    SetDTO(id: UUID(), order: 1, weight: 85, reps: 0, rir: nil, kind: "working", isCompleted: false, completedAt: nil),
                ]),
            ])],
            plans: [PlanDTO(id: UUID(), name: "PPL", notes: "", createdAt: date, days: [PlanDayDTO(id: UUID(), name: "Push", order: 0, exercises: [PlanExerciseDTO(id: UUID(), order: 0, exerciseID: exerciseID, targetSets: 3, repLower: 6, repUpper: 10, restSeconds: 150)])])],
            runs: [RunDTO(id: UUID(), startedAt: date, endedAt: date.addingTimeInterval(1800), duration: 1800, distance: 5000, elevationGain: 20, notes: "", route: [LocationSample(latitude: 52.5, longitude: 13.4, altitude: 34, timestamp: date)])],
            bodyWeights: [BodyWeightDTO(id: UUID(), date: date, weight: 81.4)]
        )
    }

    @Test func roundTripIsLossless() throws {
        let file = sample()
        let decoded = try BackupCodec.decode(BackupCodec.encode(file))
        #expect(decoded == file)
    }

    @Test func olderBackupWithoutBodyWeightsLoads() throws {
        let data = try BackupCodec.encode(sample())
        var json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        json.removeValue(forKey: "bodyWeights")
        let decoded = try BackupCodec.decode(JSONSerialization.data(withJSONObject: json))
        #expect(decoded.bodyWeights.isEmpty)
        #expect(decoded.workouts.count == 1)
    }

    @Test func rejectsNewerVersion() throws {
        var file = sample()
        file.version = BackupFile.currentVersion + 1
        let data = try BackupCodec.encode(file)
        #expect(throws: BackupError.self) { try BackupCodec.decode(data) }
    }

    @Test func csvContainsOnlyCompletedSets() {
        let csv = BackupCodec.csv(sample(), timeZone: TimeZone(identifier: "UTC")!)
        let lines = csv.split(separator: "\n")
        #expect(lines.count == 2)
        #expect(lines[1] == "2025-06-15 15:06;Push;\"Bankdrücken; eng\";1;Arbeitssatz;82,5;8;2")
    }
}
