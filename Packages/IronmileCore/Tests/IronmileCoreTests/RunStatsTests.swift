import Foundation
import Testing
@testable import IronmileCore

/// Gerade Strecke nach Norden: 1° Breite ≈ 111,2 km.
private func line(meters: Double, pace: TimeInterval, step: Double = 10, from start: Date = Date(timeIntervalSince1970: 1_750_000_000)) -> [LocationSample] {
    let count = Int(meters / step)
    return (0...count).map { i in
        let d = Double(i) * step
        return LocationSample(latitude: 52 + d / 111_195, longitude: 13, timestamp: start.addingTimeInterval(d / 1000 * pace))
    }
}

@Suite("RunStats")
struct RunStatsTests {
    @Test func trackSkipsPauses() {
        var route = line(meters: 1000, pace: 300)
        // 10 Minuten Pause, dabei 200 m weiter gegangen
        let resume = route.last!.timestamp.addingTimeInterval(600)
        var second = line(meters: 1000, pace: 300, from: resume).map { s -> LocationSample in
            var s = s
            s.latitude += 1200 / 111_195
            return s
        }
        second[0].segmentStart = true
        route += second
        let track = RunMath.track(from: route)
        #expect(abs(track.last!.distance - 2000) < 5)
        #expect(abs(track.last!.elapsed - 600) < 1)
    }

    @Test func chunksCarryPace() {
        let route = line(meters: 1000, pace: 300)
        let chunks = RunMath.chunks(route, length: 100)
        #expect(chunks.count == 10)
        #expect(abs(chunks[0].pace! - 300) < 1)
        // Stücke hängen lückenlos zusammen
        #expect(chunks[0].points.last == chunks[1].points.first)
    }

    @Test func chunksBreakAtPause() {
        var route = line(meters: 300, pace: 300)
        var second = line(meters: 300, pace: 300, from: route.last!.timestamp.addingTimeInterval(120))
        second[0].segmentStart = true
        route += second
        let chunks = RunMath.chunks(route, length: 1000)
        #expect(chunks.count == 2)
    }

    @Test func bestEffortsFindFastestSegment() {
        // 2 km in 6:00/km, dann 1 km in 4:30/km
        let slow = line(meters: 2000, pace: 360)
        let fast = line(meters: 1000, pace: 270, from: slow.last!.timestamp).map { s -> LocationSample in
            var s = s
            s.latitude += 2000 / 111_195
            return s
        }
        let route = slow + fast.dropFirst()
        let efforts = RunMath.bestEfforts(in: route, date: Date())
        #expect(efforts.count == 1)
        #expect(abs(efforts[0].time - 270) < 2)
        #expect(efforts[0].name == "1 km")
    }

    @Test func personalBestsUseRunsWithoutRoute() {
        let date = Date(timeIntervalSince1970: 1_750_000_000)
        let runs = [
            RunSample(date: date, distance: 5020, duration: 1500),
            RunSample(date: date, distance: 5000, duration: 1600),
            RunSample(date: date, distance: 7000, duration: 2000),
        ]
        let bests = RunMath.personalBests(runs)
        #expect(bests.count == 1)
        #expect(abs(bests[0].time - 1500 * 5000 / 5020) < 0.01)
    }

    @Test func weeklyDistanceSums() {
        let now = Date(timeIntervalSince1970: 1_750_000_000)
        let runs = [RunSample(date: now, distance: 5000, duration: 1500), RunSample(date: now.addingTimeInterval(-3600), distance: 3000, duration: 900)]
        let weeks = RunMath.weeklyDistance(runs, weeks: 4, endingAt: now)
        #expect(weeks.count == 4)
        #expect(weeks.last?.distance == 8000)
        #expect(weeks.last?.runs == 2)
    }

    @Test func oldRoutesWithoutSegmentFieldDecode() throws {
        let json = #"[{"latitude":52,"longitude":13,"timestamp":0,"horizontalAccuracy":5}]"#
        let samples = try JSONDecoder().decode([LocationSample].self, from: Data(json.utf8))
        #expect(samples[0].startsSegment == false)
    }
}
