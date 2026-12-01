import SwiftUI

/// Hintergrund der Hauptbildschirme: die Systemfarbe mit zwei weichen Lichtern
/// in den Farben des Bereichs. Die Glas-Karten darüber lassen sie durchscheinen.
struct AmbientBackground: View {
    var tint: Color
    var secondary: Color

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let strength = colorScheme == .dark ? 1.0 : 0.6
            ZStack(alignment: .topLeading) {
                Color(.systemGroupedBackground)
                Circle()
                    .fill(tint.opacity(0.42 * strength))
                    .frame(width: width * 1.1, height: width * 1.1)
                    .blur(radius: 100)
                    .offset(x: -width * 0.45, y: -width * 0.55)
                Circle()
                    .fill(secondary.opacity(0.26 * strength))
                    .frame(width: width * 0.9, height: width * 0.9)
                    .blur(radius: 100)
                    .offset(x: width * 0.55, y: width * 0.25)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// Zeilenhintergrund aus Glas. Ab iOS 26 echtes Liquid Glass, das das Licht
/// dahinter bricht, vorher ein dünnes Material.
struct GlassCardFill: View {
    var body: some View {
        if #available(iOS 26.0, *) {
            Color.clear
                .glassEffect(.regular.tint(Color.white.opacity(0.02)), in: .rect)
        } else {
            Rectangle()
                .fill(.thinMaterial)
        }
    }
}

extension View {
    /// Liste auf leuchtendem Hintergrund. Die Zeilen bekommen ihr Glas über `glassRows()`.
    func glassListBackground() -> some View {
        scrollContentBackground(.hidden)
            .background { AmbientBackground(tint: Brand.blue, secondary: .indigo) }
    }

    func glassRows() -> some View {
        listRowBackground(GlassCardFill())
    }
}
