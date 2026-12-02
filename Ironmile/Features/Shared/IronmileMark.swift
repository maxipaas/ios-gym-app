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

/// Wortmarke: Das Zeichen ist ein großes „I“, dahinter steht „ronmile“ kleiner und in
/// derselben Neigung. Zeichen und Schrift teilen sich eine Füllung.
/// `revealed` steuert, ob der Schriftzug hinter dem „I“ hervorgeschoben ist.
struct IronmileWordmark: View {
    enum Fill { case brand, blue, mono }

    /// Höhe des „I“ in Punkt, der Schriftzug richtet sich danach.
    var size: CGFloat = 28
    var fill: Fill = .brand
    var revealed = true
    /// Während das Startlogo heranfliegt, bleibt das eigene Zeichen verborgen.
    var showsMark = true
    /// Meldet den Rahmen des Zeichens im Fenster, für die Startanimation.
    var onMarkFrame: ((CGRect) -> Void)? = nil

    /// Neigung des Zeichens (siehe `IronmileMark`), der Schriftzug übernimmt sie.
    static let lean: CGFloat = 0.16

    /// Das „I“ füllt 84 % seines Rahmens, der Rahmen ist also etwas größer.
    private var markSide: CGFloat { size / 0.84 }
    private var fontSize: CGFloat { size * 0.82 }

    var body: some View {
        Group {
            if fill == .brand {
                // Ein Verlauf über die ganze Marke, nicht je Buchstabe neu.
                lockup(reportsFrame: true)
                    .hidden()
                    .overlay {
                        // Die Neigung ragt rechts über den Rahmen hinaus, daher etwas Luft,
                        // sonst schneidet der Verlauf das „e“ ab.
                        Rectangle()
                            .fill(Brand.gradient)
                            .padding(.horizontal, -fontSize * 0.3)
                            .mask { lockup(reportsFrame: false).fixedSize() }
                    }
            } else {
                lockup(reportsFrame: true)
                    .foregroundStyle(fill == .blue ? AnyShapeStyle(Brand.blue) : AnyShapeStyle(.primary))
            }
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Ironmile")
    }

    private func lockup(reportsFrame: Bool) -> some View {
        HStack(alignment: .lastTextBaseline, spacing: -markSide * 0.09) {
            IronmileMark()
                .fill(.foreground)
                .frame(width: markSide, height: markSide)
                // Unterkante der unteren Scheibe liegt auf der Grundlinie.
                .alignmentGuide(.lastTextBaseline) { $0.height * 0.92 }
                .opacity(showsMark ? 1 : 0)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                    if reportsFrame { onMarkFrame?(frame) }
                }
            letters
        }
    }

    private var letters: some View {
        Text("ronmile")
            .font(.system(size: fontSize, weight: .heavy, design: .rounded))
            .tracking(-fontSize * 0.02)
            .transformEffect(CGAffineTransform(a: 1, b: 0, c: -Self.lean, d: 1, tx: Self.lean * fontSize * 0.95, ty: 0))
            // Hinter dem „I“ hervorschieben: Der Schriftzug läuft aus dem Zeichen heraus.
            .visualEffect { content, proxy in
                content.offset(x: revealed ? 0 : -proxy.size.width - 4)
            }
            .opacity(revealed ? 1 : 0)
            .padding(.trailing, fontSize * 0.2)
            .clipped()
            .padding(.trailing, -fontSize * 0.2)
    }
}
