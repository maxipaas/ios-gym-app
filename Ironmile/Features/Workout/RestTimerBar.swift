import SwiftUI

/// Pausentimer unten im Training: Countdown-Ring, Restzeit, ±15 s und Abbrechen.
struct RestTimerBar: View {
    @Environment(RestTimer.self) private var timer

    var body: some View {
        if let start = timer.startDate, let end = timer.endDate {
            HStack(spacing: 14) {
                CountdownRing(start: start, end: end)
                    .frame(width: 46, height: 46)

                VStack(alignment: .leading, spacing: 1) {
                    Text(timerInterval: start...end, countsDown: true)
                        .font(.title2.weight(.bold))
                        .fontDesign(.rounded)
                        .monospacedDigit()
                    Text("Pause")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                adjustButton("−15", seconds: -15)
                adjustButton("+15", seconds: 15)

                Button {
                    withAnimation(.snappy) { timer.stop() }
                } label: {
                    Image(systemName: "xmark")
                        .font(.subheadline.weight(.bold))
                        .frame(width: 38, height: 38)
                        .background(Color.primary.opacity(0.1), in: .circle)
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Pause beenden")
            }
            .padding(.leading, 12)
            .padding(.trailing, 12)
            .padding(.vertical, 10)
            .modifier(BarSurface())
            .padding(.horizontal)
            .padding(.bottom, 6)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    private func adjustButton(_ title: String, seconds: Int) -> some View {
        Button {
            withAnimation(.snappy) { timer.adjust(by: seconds) }
        } label: {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .fontDesign(.rounded)
                .monospacedDigit()
                .frame(width: 46, height: 38)
                .background(Color.primary.opacity(0.1), in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(seconds > 0 ? "15 Sekunden länger" : "15 Sekunden kürzer")
    }
}

/// Ring, der über die Pause leerläuft, im Markenverlauf.
private struct CountdownRing: View {
    let start: Date
    let end: Date

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { context in
            let total = max(1, end.timeIntervalSince(start))
            let left = min(1, max(0, end.timeIntervalSince(context.date) / total))
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.1), lineWidth: 5)
                Circle()
                    .trim(from: 0, to: left)
                    .stroke(
                        AngularGradient(colors: [Brand.green, Brand.blue], center: .center),
                        style: StrokeStyle(lineWidth: 5, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                Image(systemName: "timer")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.secondary)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Liquid Glass ab iOS 26, sonst Material.
private struct BarSurface: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .glassEffect(.regular, in: .rect(cornerRadius: 26, style: .continuous))
                // Deckender Grund unter dem Glas, damit die Liste dahinter nicht durchscheint.
                .background(.thickMaterial, in: .rect(cornerRadius: 26, style: .continuous))
        } else {
            content
                .background(.regularMaterial, in: .rect(cornerRadius: 26, style: .continuous))
                .shadow(color: .black.opacity(0.08), radius: 12, y: 4)
        }
    }
}
