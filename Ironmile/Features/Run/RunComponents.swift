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
            RouteThumbnail(run: run)
                .frame(width: 40, height: 40)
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

/// Kleine Skizze der gelaufenen Strecke. Wird beim ersten Erscheinen nachgezeichnet.
struct RouteThumbnail: View {
    let run: Run

    @State private var points: [CGPoint] = []
    @State private var drawn = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(RunColors.run.opacity(0.12))
            if points.count > 1 {
                RouteShape(points: points)
                    .trim(from: 0, to: drawn ? 1 : 0)
                    .stroke(RunColors.run, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .padding(8)
            } else {
                Image(systemName: "figure.run")
                    .font(.headline)
                    .foregroundStyle(RunColors.run)
            }
        }
        .accessibilityHidden(true)
        .task(id: run.persistentModelID) {
            points = Self.normalized(run.route)
            if reduceMotion {
                drawn = true
            } else {
                withAnimation(.easeOut(duration: 0.9)) { drawn = true }
            }
        }
    }

    /// Route auf höchstens 80 Punkte verdünnt und in ein Einheitsquadrat eingepasst.
    static func normalized(_ route: [LocationSample]) -> [CGPoint] {
        guard route.count > 1 else { return [] }
        let step = max(1, route.count / 80)
        let sampled = stride(from: 0, to: route.count, by: step).map { route[$0] }
        let latitude = sampled.map(\.latitude), longitude = sampled.map(\.longitude)
        guard let minLat = latitude.min(), let maxLat = latitude.max(),
              let minLon = longitude.min(), let maxLon = longitude.max() else { return [] }
        // Längengrade werden zum Pol hin schmaler.
        let squeeze = cos((minLat + maxLat) / 2 * .pi / 180)
        let width = (maxLon - minLon) * squeeze, height = maxLat - minLat
        let span = max(width, height, 1e-9)
        let offsetX = (span - width) / 2, offsetY = (span - height) / 2
        return sampled.map { sample in
            CGPoint(
                x: ((sample.longitude - minLon) * squeeze + offsetX) / span,
                y: 1 - ((sample.latitude - minLat) + offsetY) / span
            )
        }
    }
}

private struct RouteShape: Shape {
    let points: [CGPoint]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addLines(points.map { CGPoint(x: rect.minX + $0.x * rect.width, y: rect.minY + $0.y * rect.height) })
        return path
    }
}
