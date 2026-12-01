import SwiftUI
import IronmileCore

/// Stilisierte Körpergrafik von vorne oder hinten. Jede Muskelgruppe ist eine eigene
/// Fläche und wird über `fill` eingefärbt. Gezeichnet in einem 200 × 400-Raster,
/// die linke Körperhälfte wird gespiegelt.
struct BodyDiagram: View {
    enum Side { case front, back }

    let side: Side
    let fill: (MuscleGroup) -> Color

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / BodyGeometry.width, size.height / BodyGeometry.height)
            let offset = CGPoint(
                x: (size.width - BodyGeometry.width * scale) / 2,
                y: (size.height - BodyGeometry.height * scale) / 2
            )
            let transform = CGAffineTransform(translationX: offset.x, y: offset.y).scaledBy(x: scale, y: scale)

            // Teile deckend in einer Ebene zeichnen, dann die Ebene abschwächen.
            // So werden Überlappungen (Hals, Schultern) nicht dunkler.
            var silhouette = context
            silhouette.opacity = 0.07
            silhouette.drawLayer { layer in
                for part in BodyGeometry.silhouetteParts {
                    layer.fill(part.applying(transform), with: .color(.primary))
                }
            }

            for region in BodyGeometry.regions(side) {
                let path = region.path.applying(transform)
                context.fill(path, with: .color(fill(region.muscle)))
                context.stroke(path, with: .color(Color(.secondarySystemGroupedBackground)), lineWidth: max(1, scale * 1.4))
            }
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
    static let idle = Color.primary.opacity(0.13)
    static let volume = Color.blue
    static let fatigue = Color.orange

    /// Wochenvolumen: je mehr Sätze, desto kräftiger. Ab 20 Sätzen voll.
    static func volume(sets: Double) -> Color {
        guard sets > 0 else { return idle }
        let t = min(sets / 20, 1)
        return volume.opacity(0.28 + 0.72 * t)
    }

    /// Erholung: frisch belastete Muskeln leuchten, erholte sind neutral.
    static func recovery(_ value: Double) -> Color {
        guard value < 0.95 else { return idle }
        return fatigue.opacity(0.3 + 0.7 * (1 - value))
    }
}

/// Formen der Körpergrafik.
enum BodyGeometry {
    static let width: CGFloat = 200
    static let height: CGFloat = 400

    struct Region {
        let muscle: MuscleGroup
        let path: Path
    }

    // MARK: Silhouette

    static let silhouetteParts: [Path] = {
        let head = Path(ellipseIn: CGRect(x: 84, y: 8, width: 32, height: 40))
        let neck = Path(roundedRect: CGRect(x: 91, y: 42, width: 18, height: 22), cornerRadius: 5)
        let limbs = [torsoHalf, upperArm, forearm, hand, thigh, shin, foot].flatMap { [$0, mirror($0)] }
        return [head, neck] + limbs
    }()

    private static let torsoHalf: Path = {
        var p = Path()
        p.move(to: CGPoint(x: 100, y: 56))
        p.addLine(to: CGPoint(x: 78, y: 59))
        p.addQuadCurve(to: CGPoint(x: 54, y: 76), control: CGPoint(x: 60, y: 61))
        p.addLine(to: CGPoint(x: 60, y: 104))
        p.addQuadCurve(to: CGPoint(x: 73, y: 168), control: CGPoint(x: 70, y: 132))
        p.addQuadCurve(to: CGPoint(x: 67, y: 206), control: CGPoint(x: 66, y: 186))
        p.addLine(to: CGPoint(x: 100, y: 212))
        p.closeSubpath()
        return p
    }()

    private static let upperArm = capsule(from: CGPoint(x: 51, y: 80), to: CGPoint(x: 43, y: 150), width: 21)
    private static let forearm = capsule(from: CGPoint(x: 42, y: 152), to: CGPoint(x: 34, y: 214), width: 17)
    private static let hand = ellipse(center: CGPoint(x: 32, y: 228), width: 13, height: 18)
    private static let thigh = capsule(from: CGPoint(x: 83, y: 206), to: CGPoint(x: 81, y: 300), width: 33)
    private static let shin = capsule(from: CGPoint(x: 81, y: 300), to: CGPoint(x: 81, y: 378), width: 22)
    private static let foot = ellipse(center: CGPoint(x: 80, y: 388), width: 22, height: 11)

    // MARK: Muskeln

    static func regions(_ side: BodyDiagram.Side) -> [Region] {
        side == .front ? front : back
    }

    private static let front: [Region] = [
        region(.chest, {
            var p = Path()
            p.move(to: CGPoint(x: 98, y: 68))
            p.addLine(to: CGPoint(x: 76, y: 68))
            p.addQuadCurve(to: CGPoint(x: 64, y: 88), control: CGPoint(x: 64, y: 71))
            p.addQuadCurve(to: CGPoint(x: 80, y: 106), control: CGPoint(x: 66, y: 104))
            p.addLine(to: CGPoint(x: 98, y: 106))
            p.closeSubpath()
            return p
        }()),
        region(.frontDelts, ellipse(center: CGPoint(x: 62, y: 80), width: 15, height: 24)),
        region(.sideDelts, ellipse(center: CGPoint(x: 51, y: 85), width: 11, height: 24)),
        region(.biceps, capsule(from: CGPoint(x: 49, y: 102), to: CGPoint(x: 44, y: 140), width: 13)),
        region(.forearms, capsule(from: CGPoint(x: 41, y: 160), to: CGPoint(x: 35, y: 204), width: 12)),
        region(.abs, {
            var p = Path()
            for row in 0..<4 {
                let y = 112 + CGFloat(row) * 16
                p.addRoundedRect(in: CGRect(x: 88, y: y, width: 11, height: 14), cornerSize: CGSize(width: 3.5, height: 3.5))
            }
            return p
        }()),
        region(.obliques, capsule(from: CGPoint(x: 78, y: 118), to: CGPoint(x: 81, y: 168), width: 9)),
        region(.quads, capsule(from: CGPoint(x: 83, y: 216), to: CGPoint(x: 82, y: 288), width: 22)),
        region(.adductors, capsule(from: CGPoint(x: 95, y: 216), to: CGPoint(x: 92, y: 254), width: 7)),
        region(.abductors, capsule(from: CGPoint(x: 70, y: 208), to: CGPoint(x: 71, y: 236), width: 7)),
        region(.calves, capsule(from: CGPoint(x: 74, y: 318), to: CGPoint(x: 76, y: 360), width: 8)),
    ].flatMap(bothSides)

    private static let back: [Region] = [
        region(.traps, {
            var p = Path()
            p.move(to: CGPoint(x: 100, y: 48))
            p.addLine(to: CGPoint(x: 90, y: 56))
            p.addQuadCurve(to: CGPoint(x: 66, y: 70), control: CGPoint(x: 74, y: 60))
            p.addLine(to: CGPoint(x: 86, y: 80))
            p.addLine(to: CGPoint(x: 100, y: 120))
            p.closeSubpath()
            return p
        }()),
        region(.rearDelts, ellipse(center: CGPoint(x: 55, y: 82), width: 16, height: 24)),
        region(.upperBack, capsule(from: CGPoint(x: 72, y: 88), to: CGPoint(x: 88, y: 104), width: 11)),
        region(.lats, {
            var p = Path()
            p.move(to: CGPoint(x: 64, y: 98))
            p.addQuadCurve(to: CGPoint(x: 90, y: 112), control: CGPoint(x: 78, y: 112))
            p.addLine(to: CGPoint(x: 92, y: 150))
            p.addQuadCurve(to: CGPoint(x: 78, y: 168), control: CGPoint(x: 84, y: 162))
            p.addQuadCurve(to: CGPoint(x: 64, y: 98), control: CGPoint(x: 64, y: 130))
            p.closeSubpath()
            return p
        }()),
        region(.lowerBack, capsule(from: CGPoint(x: 95, y: 146), to: CGPoint(x: 95, y: 190), width: 8)),
        region(.triceps, capsule(from: CGPoint(x: 48, y: 100), to: CGPoint(x: 44, y: 142), width: 13)),
        region(.forearms, capsule(from: CGPoint(x: 41, y: 160), to: CGPoint(x: 35, y: 204), width: 12)),
        region(.abductors, ellipse(center: CGPoint(x: 73, y: 198), width: 12, height: 16)),
        region(.glutes, ellipse(center: CGPoint(x: 86, y: 216), width: 28, height: 30)),
        region(.hamstrings, capsule(from: CGPoint(x: 84, y: 242), to: CGPoint(x: 82, y: 294), width: 19)),
        region(.calves, capsule(from: CGPoint(x: 80, y: 316), to: CGPoint(x: 81, y: 362), width: 15)),
    ].flatMap(bothSides)

    // MARK: Hilfen

    private static func region(_ muscle: MuscleGroup, _ path: Path) -> Region {
        Region(muscle: muscle, path: path)
    }

    private static func bothSides(_ region: Region) -> [Region] {
        [region, Region(muscle: region.muscle, path: mirror(region.path))]
    }

    private static func mirror(_ path: Path) -> Path {
        path.applying(CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: width, ty: 0))
    }

    private static func ellipse(center: CGPoint, width: CGFloat, height: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: center.x - width / 2, y: center.y - height / 2, width: width, height: height))
    }

    /// Abgerundeter Balken zwischen zwei Punkten, z. B. für Arme und Beine.
    private static func capsule(from start: CGPoint, to end: CGPoint, width: CGFloat) -> Path {
        let dx = end.x - start.x, dy = end.y - start.y
        let length = (dx * dx + dy * dy).squareRoot()
        let rect = CGRect(x: -length / 2 - width / 2, y: -width / 2, width: length + width, height: width)
        let shape = Path(roundedRect: rect, cornerRadius: width / 2)
        let transform = CGAffineTransform(translationX: (start.x + end.x) / 2, y: (start.y + end.y) / 2)
            .rotated(by: atan2(dy, dx))
        return shape.applying(transform)
    }
}
