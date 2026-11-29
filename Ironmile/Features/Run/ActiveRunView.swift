import SwiftUI
import SwiftData
import MapKit
import IronmileCore

/// Bildschirm während des Laufs: Karte oben, große Zahlen, ein Knopf.
struct ActiveRunView: View {
    @Environment(RunTracker.self) private var tracker
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var camera: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var confirmingFinish = false

    var body: some View {
        NavigationStack {
            if let run = tracker.finishedRun {
                RunDetailView(run: run) {
                    tracker.finishedRun = nil
                    dismiss()
                }
            } else {
                content
            }
        }
        .onAppear { tracker.prepare() }
        .onDisappear { tracker.stopIfIdle() }
    }

    private var content: some View {
        VStack(spacing: 0) {
            map
                .frame(maxHeight: .infinity)

            VStack(spacing: 22) {
                metrics
                controls
            }
            .padding(.horizontal, 24)
            .padding(.top, 22)
            .padding(.bottom, 12)
            .background(Color(.systemBackground))
        }
        .ignoresSafeArea(edges: .top)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: tracker.isActive ? "chevron.down" : "xmark")
                }
                .accessibilityLabel(tracker.isActive ? "Minimieren" : "Schließen")
            }
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: tracker.state)
        .sensoryFeedback(.success, trigger: tracker.splits.count) { old, new in new > old }
        .confirmationDialog("Lauf beenden?", isPresented: $confirmingFinish, titleVisibility: .visible) {
            Button("Lauf sichern") {
                if tracker.finish(in: context) == nil { dismiss() }
            }
            Button("Lauf verwerfen", role: .destructive) {
                tracker.discard()
                dismiss()
            }
            Button("Weiterlaufen", role: .cancel) {}
        } message: {
            if tracker.distance < 50 {
                Text("Unter 50 m wird der Lauf nicht gespeichert.")
            }
        }
    }

    private var map: some View {
        Map(position: $camera) {
            UserAnnotation()
            if tracker.samples.count > 1 {
                MapPolyline(coordinates: tracker.samples.map(\.coordinate))
                    .stroke(RunColors.run, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .mapControls {
            MapUserLocationButton()
        }
        .overlay(alignment: .bottom) {
            if tracker.authorizationDenied {
                StatusPill(text: "Standort nicht erlaubt. Bitte in den Einstellungen freigeben.", systemImage: "location.slash")
            } else if tracker.hasWeakSignal {
                StatusPill(text: tracker.lastFix == nil ? "Suche GPS-Signal …" : "GPS-Signal schwach", systemImage: "location")
            }
        }
    }

    private var metrics: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            VStack(spacing: 18) {
                VStack(spacing: 0) {
                    Text(RunMath.formatDuration(tracker.movingTime(at: context.date)))
                        .font(.system(size: 64, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .foregroundStyle(tracker.state == .paused ? Color.secondary : Color.primary)
                    Text(tracker.state == .paused ? "Pausiert" : "Zeit")
                        .font(.subheadline)
                        .foregroundStyle(Color.secondary)
                }
                HStack {
                    BigMetric(value: RunMath.formatKilometers(tracker.distance), label: "km")
                    BigMetric(value: RunMath.formatPace(tracker.state == .running ? tracker.currentPace : nil), label: "Pace /km")
                    BigMetric(value: RunMath.formatPace(tracker.averagePace), label: "Ø Pace /km")
                }
            }
        }
    }

    @ViewBuilder
    private var controls: some View {
        switch tracker.state {
        case .idle:
            RoundButton(systemImage: "play.fill", label: "Start", color: RunColors.run, size: 84) {
                tracker.start()
            }
            .disabled(tracker.authorizationDenied)
        case .running:
            RoundButton(systemImage: "pause.fill", label: "Pause", color: .orange, size: 84) {
                tracker.pause()
            }
        case .paused:
            HStack(spacing: 40) {
                RoundButton(systemImage: "stop.fill", label: "Beenden", color: .red, size: 72) {
                    confirmingFinish = true
                }
                RoundButton(systemImage: "play.fill", label: "Weiter", color: RunColors.run, size: 72) {
                    tracker.resume()
                }
            }
        }
    }
}

private struct BigMetric: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.title2.weight(.semibold))
                .fontDesign(.rounded)
                .monospacedDigit()
            Text(label)
                .font(.caption)
                .foregroundStyle(Color.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct RoundButton: View {
    let systemImage: String
    let label: String
    let color: Color
    let size: CGFloat
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: size * 0.36, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: size, height: size)
                .background(color, in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

private struct StatusPill: View {
    let text: String
    let systemImage: String

    var body: some View {
        Label(text, systemImage: systemImage)
            .font(.footnote.weight(.medium))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(.regularMaterial, in: .capsule)
            .padding(12)
    }
}
