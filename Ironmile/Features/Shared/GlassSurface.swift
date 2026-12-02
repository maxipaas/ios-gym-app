import SwiftUI

/// Hintergrund der Hauptbildschirme: Schwarz mit einem weichen, kühlen Licht von oben
/// und einem schwächeren von unten. Oben liegt die Wortmarke, unten die Tab-Leiste,
/// dazwischen bleibt es ruhig für die Inhalte. Die Glas-Karten fangen das Licht auf.
struct AmbientBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Group {
            if colorScheme == .light {
                Color(.systemGroupedBackground)
            } else {
                lights
                    .overlay {
                        // Feines Korn gegen Farbstufen in den Verläufen.
                        Grain.image
                            .resizable(resizingMode: .tile)
                            .opacity(0.035)
                    }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var lights: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                Color.black
                LightCone()
                    .frame(width: size.width * 1.6, height: size.height * 0.7)
                    .position(x: size.width / 2, y: -size.height * 0.04)
                LightCone(strength: 0.75)
                    .frame(width: size.width * 1.8, height: size.height * 0.6)
                    .position(x: size.width / 2, y: size.height * 1.02)
            }
        }
    }
}

/// Weicher Lichtkegel, in der Mitte am hellsten.
private struct LightCone: View {
    var strength: Double = 1

    var body: some View {
        GeometryReader { proxy in
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [
                            Color(red: 0.32, green: 0.45, blue: 0.7).opacity(0.38 * strength),
                            Color(red: 0.1, green: 0.2, blue: 0.4).opacity(0.12 * strength),
                            .clear,
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: proxy.size.width * 0.47
                    )
                )
        }
    }
}

/// Kachelbares Rauschen, einmal erzeugt.
enum Grain {
    static let image: Image = {
        let side = 128
        var bytes = [UInt8](repeating: 255, count: side * side * 4)
        var seed: UInt32 = 0x9E3779B9
        for index in 0..<(side * side) {
            seed = seed &* 1_664_525 &+ 1_013_904_223
            let value = UInt8(truncatingIfNeeded: seed >> 24)
            bytes[index * 4] = value
            bytes[index * 4 + 1] = value
            bytes[index * 4 + 2] = value
        }
        let provider = CGDataProvider(data: Data(bytes) as CFData)!
        let cgImage = CGImage(
            width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: side * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
        )!
        return Image(decorative: cgImage, scale: 2)
    }()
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
            .background { AmbientBackground() }
    }

    func glassRows() -> some View {
        listRowBackground(GlassCardFill())
    }
}
