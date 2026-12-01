import SwiftUI

/// Markenfarben: Blau steht für Kraft, Grün fürs Laufen. Das Logo verbindet beide.
enum Brand {
    static let blue = Color(red: 0.04, green: 0.52, blue: 1.0)
    static let green = Color(red: 0.19, green: 0.82, blue: 0.35)

    static let gradient = LinearGradient(
        colors: [blue, green],
        startPoint: .top,
        endPoint: .bottom
    )
}

/// Das Ironmile-Zeichen: ein aufrechtes „I“ aus Hantelscheiben und Stange,
/// leicht nach vorne geneigt wie ein Läufer. Gezeichnet in einem 100 × 100-Raster.
struct IronmileMark: Shape {
    func path(in rect: CGRect) -> Path {
        var mark = Path()
        func bar(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) {
            mark.addRoundedRect(in: CGRect(x: x, y: y, width: w, height: h), cornerSize: CGSize(width: r, height: r), style: .continuous)
        }
        // Je Ende eine große und eine kleine Scheibe, dazwischen die Stange.
        bar(18, 8, 64, 15, 6)
        bar(27, 25.5, 46, 8, 3.5)
        bar(43.5, 33, 13, 34, 2)
        bar(27, 66.5, 46, 8, 3.5)
        bar(18, 77, 64, 15, 6)

        // Neigung nach vorne, um die Mitte.
        let lean = CGAffineTransform(a: 1, b: 0, c: -0.16, d: 1, tx: 8, ty: 0)
        let scale = min(rect.width, rect.height) / 100
        let place = CGAffineTransform(translationX: rect.midX - 50 * scale, y: rect.midY - 50 * scale)
            .scaledBy(x: scale, y: scale)
        return mark.applying(lean).applying(place)
    }
}

/// Zeichen im Markenverlauf.
struct BrandMark: View {
    var body: some View {
        IronmileMark()
            .fill(Brand.gradient)
            .aspectRatio(1, contentMode: .fit)
            .accessibilityHidden(true)
    }
}

/// Das Zeichen auf der Icon-Fläche, wie auf dem Home-Bildschirm.
struct AppMarkTile: View {
    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            RoundedRectangle(cornerRadius: side * 0.225, style: .continuous)
                .fill(Color(red: 0.035, green: 0.035, blue: 0.045))
                .overlay {
                    RadialGradient(colors: [Brand.blue.opacity(0.3), .clear], center: UnitPoint(x: 0.3, y: 0.2), startRadius: 0, endRadius: side * 0.7)
                }
                .overlay {
                    BrandMark().padding(side * 0.2)
                }
                .clipShape(.rect(cornerRadius: side * 0.225, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: side * 0.225, style: .continuous)
                        .strokeBorder(.white.opacity(0.08), lineWidth: 1)
                }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
