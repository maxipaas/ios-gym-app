import ActivityKit
import SwiftUI
import WidgetKit

/// Laufender Lauf auf Sperrbildschirm und in der Dynamic Island.
struct RunLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RunActivityAttributes.self) { context in
            RunLockScreenView(state: context.state)
                .activityBackgroundTint(nil)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("Laufen", systemImage: "figure.run")
                        .font(.headline)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    ElapsedText(state: context.state)
                        .font(.title2.weight(.semibold))
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 110)
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Metric(label: "Distanz", value: "\(Format.km(context.state.distance)) km")
                        Spacer()
                        Metric(label: "Ø Pace", value: "\(Format.pace(context.state.averagePace)) /km")
                    }
                    .padding(.horizontal, 4)
                }
            } compactLeading: {
                Image(systemName: context.state.pausedElapsed == nil ? "figure.run" : "pause.fill")
            } compactTrailing: {
                Text(Format.km(context.state.distance))
                    .monospacedDigit()
            } minimal: {
                Image(systemName: "figure.run")
            }
        }
    }
}

private struct RunLockScreenView: View {
    let state: RunActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Label(state.pausedElapsed == nil ? "Laufen" : "Pausiert", systemImage: state.pausedElapsed == nil ? "figure.run" : "pause.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                ElapsedText(state: state)
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 160, alignment: .trailing)
            }
            HStack {
                Metric(label: "Distanz", value: "\(Format.km(state.distance)) km")
                Spacer()
                Metric(label: "Ø Pace", value: "\(Format.pace(state.averagePace)) /km")
            }
        }
        .padding(16)
    }
}

private struct ElapsedText: View {
    let state: RunActivityAttributes.ContentState

    var body: some View {
        Group {
            if let paused = state.pausedElapsed {
                Text(Format.duration(paused))
            } else {
                Text(timerInterval: state.timerStart...Date.distantFuture, countsDown: false)
            }
        }
        .monospacedDigit()
    }
}

private struct Metric: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline)
                .fontDesign(.rounded)
                .monospacedDigit()
        }
    }
}

/// Eigene kleine Formatierung, damit die Erweiterung IronmileCore nicht braucht.
private enum Format {
    static func km(_ meters: Double) -> String {
        String(format: "%.2f", meters / 1000).replacingOccurrences(of: ".", with: ",")
    }

    static func pace(_ seconds: TimeInterval?) -> String {
        guard let s = seconds, s.isFinite, s > 0, s < 3600 else { return "–:––" }
        let total = Int(s.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    static func duration(_ t: TimeInterval) -> String {
        let total = max(0, Int(t.rounded()))
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }
}
