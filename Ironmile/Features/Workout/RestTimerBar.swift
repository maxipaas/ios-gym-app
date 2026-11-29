import SwiftUI

/// Schwebende Pausenleiste am unteren Rand des laufenden Trainings.
struct RestTimerBar: View {
    @Environment(RestTimer.self) private var timer

    var body: some View {
        if let start = timer.startDate, let end = timer.endDate {
            HStack(spacing: 12) {
                adjustButton("−15", seconds: -15)

                VStack(spacing: 6) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Pause")
                            .font(.subheadline)
                            .foregroundStyle(Color.secondary)
                        Spacer()
                        Text(timerInterval: start...end, countsDown: true)
                            .font(.title2.weight(.semibold))
                            .fontDesign(.rounded)
                            .monospacedDigit()
                    }
                    ProgressView(timerInterval: start...end, countsDown: true) {
                        EmptyView()
                    } currentValueLabel: {
                        EmptyView()
                    }
                    .labelsHidden()
                }

                adjustButton("+15", seconds: 15)

                Button {
                    withAnimation(.snappy) { timer.stop() }
                } label: {
                    Image(systemName: "xmark")
                        .font(.subheadline.weight(.semibold))
                        .frame(width: 36, height: 36)
                        .background(Color(.tertiarySystemFill), in: .circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Pause beenden")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: .rect(cornerRadius: 22, style: .continuous))
            .shadow(color: .black.opacity(0.08), radius: 12, y: 4)
            .padding(.horizontal)
            .padding(.bottom, 6)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    private func adjustButton(_ title: String, seconds: Int) -> some View {
        Button {
            timer.adjust(by: seconds)
        } label: {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .frame(width: 44, height: 36)
                .background(Color(.tertiarySystemFill), in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(seconds > 0 ? "15 Sekunden länger" : "15 Sekunden kürzer")
    }
}
