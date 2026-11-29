import SwiftUI
import MapKit
import IronmileCore

enum RunColors {
    static let run = Color.green

    /// Grün für schnelle, Orange/Rot für langsame Abschnitte, relativ zum eigenen Lauf.
    static func pace(_ pace: TimeInterval?, fast: TimeInterval, slow: TimeInterval) -> Color {
        guard let pace, slow > fast else { return .green }
        let t = min(max((pace - fast) / (slow - fast), 0), 1)
        return Color(hue: 0.33 * (1 - t), saturation: 0.85, brightness: 0.85)
    }
}

/// Karte mit Route, nach Pace eingefärbt.
struct RouteMapView: View {
    let route: [LocationSample]
    var interactive = false

    var body: some View {
        let chunks = RunMath.chunks(route, length: 100)
        let paces = chunks.compactMap(\.pace).sorted()
        let fast = percentile(paces, 0.1)
        // Mindestens 30 s/km Spanne, damit kleine Schwankungen nicht rot erscheinen.
        let slow = max(percentile(paces, 0.9), fast + 30)

        Map(initialPosition: Self.position(for: route), interactionModes: interactive ? .all : []) {
            ForEach(Array(chunks.enumerated()), id: \.offset) { _, chunk in
                MapPolyline(coordinates: chunk.points.map(\.coordinate))
                    .stroke(RunColors.pace(chunk.pace, fast: fast, slow: slow),
                            style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            }
            if let first = route.first {
                Annotation("Start", coordinate: first.coordinate) {
                    Circle().fill(.green).stroke(.white, lineWidth: 2).frame(width: 12, height: 12)
                }
                .annotationTitles(.hidden)
            }
            if let last = route.last, route.count > 1 {
                Annotation("Ziel", coordinate: last.coordinate) {
                    Circle().fill(.red).stroke(.white, lineWidth: 2).frame(width: 12, height: 12)
                }
                .annotationTitles(.hidden)
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
    }

    /// Ausschnitt, der die ganze Route mit etwas Rand zeigt.
    static func position(for route: [LocationSample]) -> MapCameraPosition {
        guard !route.isEmpty else { return .automatic }
        let points = route.map { MKMapPoint($0.coordinate) }
        let minX = points.map(\.x).min()!, maxX = points.map(\.x).max()!
        let minY = points.map(\.y).min()!, maxY = points.map(\.y).max()!
        let width = max(maxX - minX, 500), height = max(maxY - minY, 500)
        let rect = MKMapRect(x: minX - width * 0.15, y: minY - height * 0.15, width: width * 1.3, height: height * 1.3)
        return .rect(rect)
    }

    private func percentile(_ sorted: [Double], _ p: Double) -> Double {
        guard !sorted.isEmpty else { return 0 }
        return sorted[min(sorted.count - 1, Int(Double(sorted.count - 1) * p))]
    }
}

extension LocationSample {
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

struct RunRow: View {
    let run: Run

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "figure.run")
                .font(.title3)
                .foregroundStyle(RunColors.run)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 3) {
                Text("\(RunMath.formatKilometers(run.distance)) km")
                    .font(.headline)
                    .monospacedDigit()
                Text(run.startedAt.formatted(.dateTime.weekday(.wide).day().month(.abbreviated)))
                    .font(.subheadline)
                    .foregroundStyle(Color.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text(RunMath.formatDuration(run.duration))
                Text("\(RunMath.formatPace(run.averagePace)) /km")
                    .foregroundStyle(Color.secondary)
            }
            .font(.subheadline)
            .monospacedDigit()
        }
        .padding(.vertical, 2)
    }
}
