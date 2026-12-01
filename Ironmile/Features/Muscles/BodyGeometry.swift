import SwiftUI
#if canImport(IronmileCore)
import IronmileCore
#endif

/// Formen der Körpergrafik in einem 200 × 400-Raster. Gezeichnet wird die linke
/// Bildhälfte, die rechte entsteht durch Spiegeln. Alle Umrisse sind weiche
/// Kurven durch wenige Stützpunkte (Catmull-Rom), damit sie organisch wirken.
enum BodyGeometry {
    static let width: CGFloat = 200
    static let height: CGFloat = 400

    enum Side { case front, back }

    struct Region {
        let muscle: MuscleGroup
        let path: Path
    }

    // MARK: Silhouette

    static let silhouette: Path = {
        // Außenkontur der linken Hälfte, vom Kinn über Schulter, Arm und Bein bis in den Schritt.
        let contour: [CGPoint] = [
            P(100, 47), P(93, 50), P(91, 58), P(82, 63), P(64, 66), P(52, 72), P(46, 88),
            P(45, 114), P(45, 146), P(40, 178), P(36, 206), P(32, 220), P(34, 234), P(40, 236),
            P(44, 224), P(45, 208), P(51, 178), P(56, 150), P(60, 124), P(64, 104),
            P(68, 128), P(69, 156), P(65, 188), P(63, 222), P(66, 262), P(70, 292),
            P(67, 322), P(72, 352), P(74, 376), P(69, 388), P(73, 395), P(88, 395),
            P(89, 378), P(90, 350), P(93, 322), P(93, 294), P(96, 258), P(98, 232), P(100, 220),
        ]
        var half = smoothOpen(contour)
        half.closeSubpath()
        let head = Path(ellipseIn: CGRect(x: 86, y: 10, width: 28, height: 38))
        let body = half.union(mirror(half))
        return body.union(head)
    }()

    // MARK: Muskeln

    static func regions(_ side: Side) -> [Region] {
        side == .front ? front : back
    }

    private static let front: [Region] = [
        region(.chest, [P(98, 70), P(84, 68), P(70, 72), P(64, 84), P(68, 98), P(80, 106), P(92, 106), P(98, 102)]),
        region(.frontDelts, [P(66, 70), P(58, 73), P(55, 86), P(58, 99), P(64, 90), P(67, 80)]),
        region(.sideDelts, [P(53, 75), P(48, 86), P(48, 100), P(52, 103), P(54, 88)]),
        region(.biceps, [P(56, 106), P(51, 118), P(49, 134), P(52, 145), P(57, 140), P(60, 124), P(61, 109)]),
        region(.forearms, [P(48, 154), P(43, 172), P(40, 196), P(43, 204), P(47, 192), P(52, 172), P(55, 156)]),
        roundedRegion(.abs, CGRect(x: 89, y: 110, width: 9, height: 14)),
        roundedRegion(.abs, CGRect(x: 89, y: 127, width: 9, height: 14)),
        roundedRegion(.abs, CGRect(x: 89, y: 144, width: 9, height: 14)),
        region(.abs, [P(89, 162), P(98, 161), P(98, 192), P(93, 190), P(89, 176)]),
        region(.obliques, [P(79, 112), P(75, 126), P(75, 150), P(78, 170), P(85, 182), P(86, 158), P(86, 126), P(84, 113)]),
        region(.abductors, [P(70, 192), P(66, 206), P(68, 226), P(72, 218), P(74, 200)]),
        region(.quads, [P(76, 208), P(70, 236), P(70, 270), P(76, 290), P(86, 294), P(92, 280), P(91, 250), P(86, 222)]),
        region(.adductors, [P(91, 222), P(95, 230), P(97, 246), P(94, 262), P(92, 244)]),
        region(.calves, [P(88, 316), P(91, 334), P(89, 356), P(85, 344), P(85, 324)]),
        region(.calves, [P(71, 318), P(69, 338), P(73, 358), P(76, 340), P(75, 322)]),
    ].flatMap(bothSides)

    private static let back: [Region] = [
        region(.traps, [P(100, 48), P(94, 54), P(86, 62), P(70, 69), P(82, 76), P(90, 92), P(96, 112), P(100, 122)]),
        region(.rearDelts, [P(64, 70), P(54, 74), P(48, 88), P(51, 102), P(60, 94), P(66, 82)]),
        region(.upperBack, [P(74, 80), P(84, 84), P(90, 98), P(86, 110), P(78, 104), P(70, 92)]),
        region(.lats, [P(66, 98), P(76, 108), P(88, 118), P(93, 136), P(90, 156), P(80, 170), P(72, 158), P(68, 128)]),
        region(.lowerBack, [P(93, 140), P(98, 136), P(98, 190), P(92, 192), P(90, 166)]),
        region(.triceps, [P(55, 106), P(50, 118), P(49, 136), P(53, 146), P(58, 136), P(61, 118), P(60, 106)]),
        region(.forearms, [P(48, 154), P(43, 172), P(40, 196), P(43, 204), P(47, 192), P(52, 172), P(55, 156)]),
        region(.abductors, [P(74, 178), P(68, 190), P(70, 200), P(80, 194), P(86, 184)]),
        region(.glutes, [P(76, 196), P(68, 210), P(72, 228), P(86, 236), P(98, 230), P(98, 200), P(88, 192)]),
        region(.hamstrings, [P(72, 240), P(68, 262), P(72, 286), P(80, 296), P(88, 292), P(94, 266), P(94, 244), P(84, 238)]),
        region(.calves, [P(78, 304), P(70, 316), P(69, 336), P(75, 356), P(82, 352), P(89, 334), P(90, 314), P(85, 304)]),
    ].flatMap(bothSides)

    // MARK: Hilfen

    private static func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    private static func region(_ muscle: MuscleGroup, _ points: [CGPoint]) -> Region {
        Region(muscle: muscle, path: smoothClosed(points))
    }

    private static func roundedRegion(_ muscle: MuscleGroup, _ rect: CGRect) -> Region {
        Region(muscle: muscle, path: Path(roundedRect: rect, cornerRadius: 3.5, style: .continuous))
    }

    private static func bothSides(_ region: Region) -> [Region] {
        [region, Region(muscle: region.muscle, path: mirror(region.path))]
    }

    static func mirror(_ path: Path) -> Path {
        path.applying(CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: width, ty: 0))
    }

    /// Geschlossene Kurve durch alle Punkte.
    private static func smoothClosed(_ points: [CGPoint]) -> Path {
        var path = Path()
        let n = points.count
        path.move(to: points[0])
        for i in 0..<n {
            let p0 = points[(i - 1 + n) % n], p1 = points[i], p2 = points[(i + 1) % n], p3 = points[(i + 2) % n]
            path.addCurve(to: p2, control1: control(p0, p1, p2, forward: true), control2: control(p1, p2, p3, forward: false))
        }
        path.closeSubpath()
        return path
    }

    /// Offene Kurve durch alle Punkte, die Enden laufen gerade aus.
    private static func smoothOpen(_ points: [CGPoint]) -> Path {
        var path = Path()
        let padded = [points[0]] + points + [points[points.count - 1]]
        path.move(to: points[0])
        for i in 1..<(padded.count - 2) {
            let p0 = padded[i - 1], p1 = padded[i], p2 = padded[i + 1], p3 = padded[i + 2]
            path.addCurve(to: p2, control1: control(p0, p1, p2, forward: true), control2: control(p1, p2, p3, forward: false))
        }
        return path
    }

    private static func control(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, forward: Bool) -> CGPoint {
        let k: CGFloat = 1 / 6
        return forward
            ? CGPoint(x: b.x + (c.x - a.x) * k, y: b.y + (c.y - a.y) * k)
            : CGPoint(x: b.x - (c.x - a.x) * k, y: b.y - (c.y - a.y) * k)
    }
}
