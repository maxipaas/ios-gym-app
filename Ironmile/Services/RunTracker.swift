import ActivityKit
import AVFoundation
import CoreLocation
import Foundation
import SwiftData
import IronmileCore

/// Zeichnet einen Lauf per GPS auf. Läuft auch bei gesperrtem Bildschirm weiter
/// (Background Mode „location“ plus `CLBackgroundActivitySession`).
@MainActor
@Observable
final class RunTracker {
    enum State { case idle, running, paused }

    private(set) var state: State = .idle
    /// Angenommene GPS-Punkte seit dem Start.
    private(set) var samples: [LocationSample] = []
    private(set) var distance: Double = 0
    private(set) var splits: [TimeInterval] = []
    /// Letzte Position, auch vor dem Start (für Karte und GPS-Anzeige).
    private(set) var lastFix: CLLocation?
    private(set) var authorizationDenied = false
    private(set) var startDate: Date?
    /// Wird nach dem Beenden gesetzt, damit die Ansicht die Zusammenfassung zeigen kann.
    var finishedRun: Run?
    /// Lauf-Ansicht anzeigen.
    var isPresented = false

    private var accumulated: TimeInterval = 0
    private var segmentStartedAt: Date?
    private var nextIsSegmentStart = false
    private var lastAccepted: LocationSample?
    private var updatesTask: Task<Void, Never>?
    private var serviceSession: CLServiceSession?
    private var backgroundSession: CLBackgroundActivitySession?
    private var activity: Activity<RunActivityAttributes>?
    private var lastActivityUpdate = Date.distantPast
    private let voice = VoiceCoach()

    var isActive: Bool { state != .idle }

    /// Bewegungszeit ohne Pausen.
    func movingTime(at now: Date = Date()) -> TimeInterval {
        accumulated + (segmentStartedAt.map { now.timeIntervalSince($0) } ?? 0)
    }

    var averagePace: TimeInterval? {
        RunMath.pace(distance: distance, duration: movingTime())
    }

    /// Pace der letzten ~30 Sekunden.
    var currentPace: TimeInterval? {
        let recent = samples.suffix(60)
        guard let last = recent.last,
              last.timestamp.timeIntervalSince(Date()) > -15,
              !recent.dropFirst().contains(where: \.startsSegment)
        else { return nil }
        let track = RunMath.track(from: Array(recent))
        return RunMath.rollingPace(track: track, window: 30)
    }

    /// Kein brauchbarer GPS-Punkt in den letzten 10 Sekunden.
    var hasWeakSignal: Bool {
        guard let lastFix else { return true }
        return lastFix.horizontalAccuracy > RunMath.maxAccuracy || lastFix.timestamp.timeIntervalSinceNow < -10
    }

    // MARK: - Ablauf

    /// Startet GPS schon vor dem Lauf, damit beim Start ein Signal da ist.
    func prepare() {
        guard updatesTask == nil else { return }
        serviceSession = CLServiceSession(authorization: .whenInUse)
        updatesTask = Task { [weak self] in
            do {
                for try await update in CLLocationUpdate.liveUpdates(.fitness) {
                    guard let self else { return }
                    if update.authorizationDenied || update.authorizationDeniedGlobally {
                        self.authorizationDenied = true
                    }
                    if let location = update.location {
                        self.authorizationDenied = false
                        self.handle(location)
                    }
                }
            } catch {
                // Abgebrochen
            }
        }
    }

    func start() {
        prepare()
        backgroundSession = CLBackgroundActivitySession()
        samples = []
        distance = 0
        splits = []
        accumulated = 0
        lastAccepted = nil
        nextIsSegmentStart = false
        startDate = Date()
        segmentStartedAt = Date()
        state = .running
        voice.prepare()
        startActivity()
    }

    func pause() {
        guard state == .running else { return }
        accumulated = movingTime()
        segmentStartedAt = nil
        nextIsSegmentStart = true
        state = .paused
        updateActivity(force: true)
    }

    func resume() {
        guard state == .paused else { return }
        segmentStartedAt = Date()
        state = .running
        updateActivity(force: true)
    }

    /// Speichert den Lauf. Unter 50 m wird nichts gespeichert.
    @discardableResult
    func finish(in context: ModelContext) -> Run? {
        let duration = movingTime()
        let end = Date()
        defer { reset() }
        guard distance >= 50, let startDate else { return nil }

        let run = Run(startedAt: startDate)
        run.endedAt = end
        run.duration = duration
        run.distance = distance
        run.elevationGain = RunMath.elevationGain(samples.compactMap(\.altitude))
        run.routeData = try? JSONEncoder().encode(samples)
        context.insert(run)
        try? context.save()
        finishedRun = run
        return run
    }

    func discard() {
        reset()
    }

    /// Beendet GPS, wenn die Ansicht ohne Lauf geschlossen wird.
    func stopIfIdle() {
        guard state == .idle else { return }
        stopUpdates()
    }

    private func reset() {
        state = .idle
        accumulated = 0
        segmentStartedAt = nil
        startDate = nil
        samples = []
        distance = 0
        splits = []
        backgroundSession?.invalidate()
        backgroundSession = nil
        endActivity()
        stopUpdates()
    }

    private func stopUpdates() {
        updatesTask?.cancel()
        updatesTask = nil
        serviceSession?.invalidate()
        serviceSession = nil
    }

    // MARK: - GPS

    private func handle(_ location: CLLocation) {
        lastFix = location
        guard state == .running else { return }

        let sample = LocationSample(
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude,
            altitude: location.verticalAccuracy >= 0 && location.verticalAccuracy <= 15 ? location.altitude : nil,
            timestamp: location.timestamp,
            horizontalAccuracy: location.horizontalAccuracy,
            segmentStart: nextIsSegmentStart || lastAccepted == nil ? true : nil
        )
        // Nach einer Pause zählt der Abstand zum letzten Punkt nicht, daher kein Sprung-Test.
        let previous = sample.startsSegment ? nil : lastAccepted
        guard RunMath.isAcceptable(sample, after: previous) else { return }

        if let previous {
            distance += RunMath.distance(previous, sample)
        }
        samples.append(sample)
        lastAccepted = sample
        nextIsSegmentStart = false

        let completedKm = Int(distance / 1000)
        if completedKm > splits.count {
            let track = RunMath.track(from: samples)
            splits = RunMath.splits(track: track)
            if completedKm == splits.count {
                voice.announce(kilometer: completedKm, time: movingTime(), averagePace: averagePace, lastSplit: splits.last)
            }
        }
        updateActivity(force: false)
    }

    // MARK: - Live Activity

    private func activityState() -> RunActivityAttributes.ContentState {
        let elapsed = movingTime()
        return RunActivityAttributes.ContentState(
            timerStart: Date().addingTimeInterval(-elapsed),
            pausedElapsed: state == .paused ? elapsed : nil,
            distance: distance,
            averagePace: averagePace
        )
    }

    private func startActivity() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        activity = try? Activity.request(
            attributes: RunActivityAttributes(),
            content: ActivityContent(state: activityState(), staleDate: nil)
        )
        lastActivityUpdate = Date()
    }

    /// Höchstens alle 5 Sekunden, damit iOS die Updates nicht drosselt.
    private func updateActivity(force: Bool) {
        guard let activity, force || Date().timeIntervalSince(lastActivityUpdate) >= 5 else { return }
        lastActivityUpdate = Date()
        let content = ActivityContent(state: activityState(), staleDate: nil)
        Task { await activity.update(content) }
    }

    private func endActivity() {
        guard let activity else { return }
        self.activity = nil
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
    }
}

/// Sprachansage pro Kilometer. Andere Audio-Apps werden kurz leiser gestellt.
@MainActor
final class VoiceCoach: NSObject, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()

    var isEnabled: Bool {
        UserDefaults.standard.object(forKey: Prefs.runVoice) as? Bool ?? true
    }

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func prepare() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .voicePrompt, options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
    }

    func announce(kilometer: Int, time: TimeInterval, averagePace: TimeInterval?, lastSplit: TimeInterval?) {
        guard isEnabled else { return }
        var parts = ["\(kilometer) Kilometer", "Zeit \(Self.spoken(time))"]
        if let averagePace {
            parts.append("Durchschnitt \(Self.spoken(averagePace)) pro Kilometer")
        }
        if let lastSplit, kilometer > 1 {
            parts.append("letzter Kilometer \(Self.spoken(lastSplit))")
        }
        let utterance = AVSpeechUtterance(string: parts.joined(separator: ". ") + ".")
        utterance.voice = AVSpeechSynthesisVoice(language: "de-DE")
        try? AVAudioSession.sharedInstance().setActive(true)
        synthesizer.speak(utterance)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// 330 → „5 Minuten 30“, 3725 → „1 Stunde 2 Minuten“.
    static func spoken(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded())
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 { return "\(h) \(h == 1 ? "Stunde" : "Stunden") \(m) Minuten" }
        if m == 0 { return "\(s) Sekunden" }
        return s == 0 ? "\(m) \(m == 1 ? "Minute" : "Minuten")" : "\(m) \(m == 1 ? "Minute" : "Minuten") \(s)"
    }
}
