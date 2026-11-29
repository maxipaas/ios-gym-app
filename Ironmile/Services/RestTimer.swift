import Foundation
import Observation
import UserNotifications
import ActivityKit

/// Pausentimer. Läuft über ein Enddatum, damit er auch weiterzählt, wenn die App
/// im Hintergrund ist. Am Ende kommt eine lokale Benachrichtigung; parallel zeigt
/// eine Live Activity den Countdown auf Sperrbildschirm und Dynamic Island.
@MainActor
@Observable
final class RestTimer {
    private(set) var startDate: Date?
    private(set) var endDate: Date?
    private(set) var exerciseName = ""
    /// Zählt hoch, wenn eine Pause regulär abläuft (Auslöser für Haptik).
    private(set) var finishedCount = 0

    @ObservationIgnored private var activity: Activity<RestTimerAttributes>?
    @ObservationIgnored private var finishTask: Task<Void, Never>?
    @ObservationIgnored private var askedForPermission = false

    private static let notificationID = "ironmile.rest-timer"

    var isRunning: Bool { endDate != nil }

    func start(seconds: Int, exercise: String) {
        let now = Date()
        startDate = now
        endDate = now.addingTimeInterval(TimeInterval(seconds))
        exerciseName = exercise
        scheduleFinish()
        requestPermissionIfNeeded()
        startActivity()
    }

    /// Pause verlängern oder verkürzen (z. B. ±15 s).
    func adjust(by seconds: Int) {
        guard let endDate else { return }
        let earliest = Date().addingTimeInterval(1)
        self.endDate = max(earliest, endDate.addingTimeInterval(TimeInterval(seconds)))
        scheduleFinish()
        updateActivity()
    }

    func stop() {
        finishTask?.cancel()
        finishTask = nil
        startDate = nil
        endDate = nil
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.notificationID])
        endActivity()
    }

    // MARK: - Ablauf

    private func scheduleFinish() {
        guard let endDate else { return }
        let interval = max(1, endDate.timeIntervalSinceNow)

        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.notificationID])
        let content = UNMutableNotificationContent()
        content.title = "Pause vorbei"
        content.body = exerciseName.isEmpty ? "Weiter geht’s." : "Weiter mit \(exerciseName)."
        content.sound = .default
        content.interruptionLevel = .timeSensitive
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        center.add(UNNotificationRequest(identifier: Self.notificationID, content: content, trigger: trigger))

        finishTask?.cancel()
        finishTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(interval))
            guard !Task.isCancelled else { return }
            self?.finish()
        }
    }

    private func finish() {
        startDate = nil
        endDate = nil
        finishedCount += 1
        endActivity()
    }

    private func requestPermissionIfNeeded() {
        guard !askedForPermission else { return }
        askedForPermission = true
        Task {
            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        }
    }

    // MARK: - Live Activity

    private var contentState: RestTimerAttributes.ContentState? {
        guard let startDate, let endDate else { return nil }
        return .init(startDate: startDate, endDate: endDate)
    }

    private func startActivity() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled, let state = contentState else { return }
        if activity != nil {
            updateActivity()
            return
        }
        activity = try? Activity.request(
            attributes: RestTimerAttributes(exerciseName: exerciseName),
            content: ActivityContent(state: state, staleDate: state.endDate),
            pushType: nil
        )
    }

    private func updateActivity() {
        guard let activity, let state = contentState else { return }
        Task {
            await activity.update(ActivityContent(state: state, staleDate: state.endDate))
        }
    }

    private func endActivity() {
        guard let activity else { return }
        self.activity = nil
        Task {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}

/// Zeigt die "Pause vorbei"-Benachrichtigung auch, wenn die App im Vordergrund ist.
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }
}
