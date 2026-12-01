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

/// Zeilenhintergrund aus mattiertem Glas.
struct GlassCardFill: View {
    var body: some View {
        Rectangle()
            .fill(.regularMaterial)
            .overlay(Color(.secondarySystemGroupedBackground).opacity(0.25))
    }
}

extension View {
    /// Liste auf leuchtendem Hintergrund. Die Zeilen bekommen ihr Glas über `glassRows()`.
    func glassListBackground(tint: Color, secondary: Color) -> some View {
        scrollContentBackground(.hidden)
            .background { AmbientBackground(tint: tint, secondary: secondary) }
    }

    func glassRows() -> some View {
        listRowBackground(GlassCardFill())
    }
}
