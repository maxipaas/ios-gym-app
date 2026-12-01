import SwiftUI

/// Übergang vom statischen Startbild in die App. Das Logo steht an derselben Stelle
/// wie im Launch-Screen, ein Lichtschein läuft darüber, dann zoomt es nach vorne weg.
struct SplashView: View {
    let onFinished: () -> Void

    private enum Phase { case still, shine, exit }
    @State private var phase: Phase = .still
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Größe des Zeichens im Launch-Screen (LaunchMark, 120 pt).
    private let markSize: CGFloat = 120

    var body: some View {
        ZStack {
            Color("LaunchBackground")
                .ignoresSafeArea()

            BrandMark()
                .frame(width: markSize, height: markSize)
                .overlay { shine }
                .scaleEffect(phase == .exit ? 9 : (phase == .shine ? 0.94 : 1))
                .opacity(phase == .exit ? 0 : 1)
                .blur(radius: phase == .exit ? 6 : 0)

            Text("Ironmile")
                .font(.title2.weight(.bold))
                .fontDesign(.rounded)
                .foregroundStyle(.white)
                .offset(y: markSize / 2 + 34)
                .opacity(phase == .shine ? 1 : 0)
                .offset(y: phase == .still ? 8 : 0)
        }
        .opacity(phase == .exit ? 0 : 1)
        .allowsHitTesting(phase != .exit)
        .task { await run() }
        .accessibilityHidden(true)
    }

    /// Heller Streifen, der schräg über das Zeichen läuft.
    private var shine: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            LinearGradient(
                colors: [.clear, .white.opacity(0.85), .clear],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: width * 0.45)
            .rotationEffect(.degrees(18))
            .offset(x: phase == .still ? -width * 0.8 : width * 1.3)
        }
        .mask(IronmileMark())
        .allowsHitTesting(false)
    }

    private func run() async {
        if reduceMotion {
            try? await Task.sleep(for: .milliseconds(350))
            withAnimation(.easeOut(duration: 0.3)) { phase = .exit }
            try? await Task.sleep(for: .milliseconds(300))
            onFinished()
            return
        }
        try? await Task.sleep(for: .milliseconds(120))
        withAnimation(.easeInOut(duration: 0.75)) { phase = .shine }
        try? await Task.sleep(for: .milliseconds(850))
        withAnimation(.easeIn(duration: 0.42)) { phase = .exit }
        try? await Task.sleep(for: .milliseconds(420))
        onFinished()
    }
}
