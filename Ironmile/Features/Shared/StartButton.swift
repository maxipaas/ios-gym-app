import SwiftUI

/// Runder Start-Knopf mit Glas-Oberfläche (ab iOS 26) und einem ruhigen Puls,
/// der zeigt: Hier geht es los. Bei „Bewegung reduzieren“ bleibt der Puls aus.
struct StartOrb<Label: View>: View {
    var tint: Color
    var size: CGFloat = 64
    var pulses = true
    @ViewBuilder var label: Label

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if pulses && !reduceMotion {
                PulseRings(tint: tint)
                    .frame(width: size, height: size)
            }
            orb
        }
        .frame(width: size, height: size)
    }

    @ViewBuilder
    private var orb: some View {
        let content = label
            .foregroundStyle(.white)
            .frame(width: size, height: size)

        if #available(iOS 26.0, *) {
            content
                .glassEffect(.regular.tint(tint).interactive(), in: .circle)
        } else {
            content
                .background {
                    Circle()
                        .fill(tint.gradient)
                        .overlay(Circle().strokeBorder(.white.opacity(0.18), lineWidth: 1))
                }
        }
    }
}

/// Zwei Ringe, die langsam nach außen laufen und verblassen.
private struct PulseRings: View {
    let tint: Color
    private let period = 2.8

    var body: some View {
        TimelineView(.animation) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            ZStack {
                ForEach(0..<2, id: \.self) { index in
                    let phase = (time / period + Double(index) / 2).truncatingRemainder(dividingBy: 1)
                    let eased = 1 - pow(1 - phase, 3)
                    Circle()
                        .strokeBorder(tint, lineWidth: 1.5)
                        .scaleEffect(1 + eased * 0.55)
                        .opacity((1 - phase) * 0.45)
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// Drückt sanft ein, ohne den Zeilenhintergrund der Liste zu verändern.
struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(.rect)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
    }
}
