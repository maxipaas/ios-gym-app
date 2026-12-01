import SwiftUI

/// Übergang vom schwarzen Startbild in die App: Das Logo blendet ein, ein Lichtschein
/// läuft darüber, dann zoomt es nach vorne weg und gibt die App frei.
struct SplashView: View {
    let onFinished: () -> Void

    private enum Phase { case hidden, still, shine, exit }
    @State private var phase: Phase = .hidden
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let markSize: CGFloat = 120

    var body: some View {
        ZStack {
            Color("LaunchBackground")
                .ignoresSafeArea()

            BrandMark()
                .frame(width: markSize, height: markSize)
                .overlay { shine }
                .scaleEffect(markScale)
                .opacity(phase == .hidden || phase == .exit ? 0 : 1)
                .blur(radius: phase == .exit ? 6 : 0)

            Text("Ironmile")
                .font(.title2.weight(.bold))
                .fontDesign(.rounded)
                .foregroundStyle(.white)
                .offset(y: markSize / 2 + 34)
                .opacity(phase == .shine ? 1 : 0)
                .offset(y: phase == .shine ? 0 : 8)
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
            .offset(x: phase == .hidden || phase == .still ? -width * 0.8 : width * 1.3)
        }
        .mask(IronmileMark())
        .allowsHitTesting(false)
    }

    private var markScale: CGFloat {
        switch phase {
        case .hidden: 0.8
        case .still: 1
        case .shine: 0.94
        case .exit: 9
        }
    }

    private func run() async {
        if reduceMotion {
            phase = .still
            try? await Task.sleep(for: .milliseconds(500))
            withAnimation(.easeOut(duration: 0.3)) { phase = .exit }
            try? await Task.sleep(for: .milliseconds(300))
            onFinished()
            return
        }
        withAnimation(.spring(duration: 0.55, bounce: 0.3)) { phase = .still }
        try? await Task.sleep(for: .milliseconds(450))
        withAnimation(.easeInOut(duration: 0.75)) { phase = .shine }
        try? await Task.sleep(for: .milliseconds(850))
        withAnimation(.easeIn(duration: 0.42)) { phase = .exit }
        try? await Task.sleep(for: .milliseconds(420))
        onFinished()
    }
}
