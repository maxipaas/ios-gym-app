import SwiftUI
import IronmileCore

/// Stilisierte Körpergrafik von vorne oder hinten. Jede Muskelgruppe ist eine eigene
/// Fläche und wird über `fill` eingefärbt. Farbwechsel werden mitanimiert.
struct BodyDiagram: View {
    typealias Side = BodyGeometry.Side

    let side: Side
    let fill: (MuscleGroup) -> Color

    var body: some View {
        GeometryReader { proxy in
            let scale = min(proxy.size.width / BodyGeometry.width, proxy.size.height / BodyGeometry.height)
            ZStack(alignment: .topLeading) {
                BodyGeometry.silhouette
                    .fill(Color.primary.opacity(0.07))
                ForEach(Array(BodyGeometry.regions(side).enumerated()), id: \.offset) { _, region in
                    region.path.fill(fill(region.muscle).gradient)
                }
            }
            .frame(width: BodyGeometry.width, height: BodyGeometry.height, alignment: .topLeading)
            .scaleEffect(scale, anchor: .topLeading)
            .frame(width: BodyGeometry.width * scale, height: BodyGeometry.height * scale, alignment: .topLeading)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(BodyGeometry.width / BodyGeometry.height, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// Vorder- und Rückseite nebeneinander.
struct BodyDiagramPair: View {
    var showsLabels = true
    let fill: (MuscleGroup) -> Color

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            side(.front, label: "Vorne")
            side(.back, label: "Hinten")
        }
    }

    private func side(_ side: BodyDiagram.Side, label: String) -> some View {
        VStack(spacing: 6) {
            BodyDiagram(side: side, fill: fill)
            if showsLabels {
                Text(label)
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

enum MuscleColors {
    /// Noch nicht belasteter Muskel: nur leicht vom Körper abgehoben.
    static let idle = Color.primary.opacity(0.11)
    static let volume = Brand.blue
    static let fatigue = Color.orange

    /// Wochenvolumen: je mehr Sätze, desto kräftiger. Ab 20 Sätzen voll.
    static func volume(sets: Double) -> Color {
        guard sets > 0 else { return idle }
        let t = min(sets / 20, 1)
        return volume.opacity(0.45 + 0.55 * t)
    }

    /// Erholung: frisch belastete Muskeln leuchten, erholte sind neutral.
    static func recovery(_ value: Double) -> Color {
        guard value < 0.95 else { return idle }
        return fatigue.opacity(0.45 + 0.55 * (1 - value))
    }
}
