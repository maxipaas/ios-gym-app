import SwiftUI

/// Übergang vom Startbild in die App: Das Logo steht kurz auf Schwarz wie das
/// System-Startbild, holt Schwung und fliegt in die Wortmarke oben im Training-Tab.
struct SplashView: View {
    let onFinished: () -> Void

    @Environment(LaunchHandoff.self) private var handoff
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Gleiche Größe wie `LaunchMark` im Startbild, damit der Wechsel nicht springt.
    private let markSize: CGFloat = 120

    @State private var windUp = false
    @State private var flyX = false
    @State private var flyY = false
    @State private var backdropGone = false
    @State private var streak = false

    var body: some View {
        GeometryReader { proxy in
            let window = proxy.frame(in: .global)
            let start = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
            let target = targetFrame(in: window, size: proxy.size)
            let end = CGPoint(x: target.midX, y: target.midY)
            let landedScale = target.width / markSize

            ZStack {
                Color("LaunchBackground")
                    .opacity(backdropGone ? 0 : 1)

                BrandMark()
                    .frame(width: markSize, height: markSize)
                    .scaleEffect(flyY ? landedScale : (windUp ? 1.08 : 1))
                    .blur(radius: streak ? 3 : 0)
                    .position(
                        x: flyX ? end.x : start.x,
                        y: flyY ? end.y : start.y + (windUp ? 10 : 0)
                    )
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(!backdropGone)
        .task { await run() }
        .accessibilityHidden(true)
    }

    /// Zielrahmen im eigenen Koordinatenraum. Ohne Meldung der Wortmarke fliegt
    /// das Logo an die Stelle, an der sie normalerweise steht.
    private func targetFrame(in window: CGRect, size: CGSize) -> CGRect {
        if let frame = handoff.markFrame {
            return frame.offsetBy(dx: -window.minX, dy: -window.minY)
        }
        return CGRect(x: 20, y: 64, width: 24, height: 24)
    }

    private func run() async {
        // Das Logo steht erst ruhig, so wie es das System-Startbild zeigt.
        try? await Task.sleep(for: .milliseconds(450))

        if reduceMotion {
            withAnimation(.easeOut(duration: 0.3)) { backdropGone = true }
            handoff.stage = .landed
            try? await Task.sleep(for: .milliseconds(300))
            onFinished()
            return
        }

        // Schwung holen: kurz größer und einen Hauch nach unten.
        withAnimation(.easeInOut(duration: 0.18)) { windUp = true }
        try? await Task.sleep(for: .milliseconds(180))

        // Swoosh: Waagerecht zieht es früh nach links, senkrecht schießt es
        // erst spät nach oben. So entsteht ein Bogen statt einer geraden Linie.
        withAnimation(.timingCurve(0.3, 0, 0.2, 1, duration: 0.62)) { flyX = true }
        withAnimation(.timingCurve(0.55, 0, 0.25, 1, duration: 0.62)) { flyY = true }
        withAnimation(.easeIn(duration: 0.12)) { streak = true }
        withAnimation(.easeInOut(duration: 0.5).delay(0.1)) { backdropGone = true }
        try? await Task.sleep(for: .milliseconds(260))
        withAnimation(.easeOut(duration: 0.25)) { streak = false }
        try? await Task.sleep(for: .milliseconds(360))

        // Gelandet: Der Schriftzug schiebt sich aus dem „I“ heraus.
        handoff.stage = .landed
        try? await Task.sleep(for: .milliseconds(60))
        onFinished()
    }
}
