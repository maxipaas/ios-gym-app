import SwiftUI
import IronmileCore

/// Farben des Coaches: ein eigener Verlauf, damit er sich vom Rest der App abhebt.
enum CoachStyle {
    static let colors: [Color] = [
        Color(red: 0.55, green: 0.42, blue: 1.0),
        Color(red: 0.98, green: 0.38, blue: 0.62),
        Color(red: 1.0, green: 0.62, blue: 0.28),
        Color(red: 0.36, green: 0.78, blue: 1.0),
        Color(red: 0.55, green: 0.42, blue: 1.0),
    ]

    static let gradient = LinearGradient(
        colors: [colors[0], colors[1], colors[2]],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

/// Funkel-Symbol des Coaches. Atmet sanft, solange es etwas zu tun gibt.
struct CoachSymbol: View {
    var isActive = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Image(systemName: "sparkles")
            .foregroundStyle(isActive ? AnyShapeStyle(CoachStyle.gradient) : AnyShapeStyle(Color.secondary))
            .symbolEffect(.breathe, isActive: isActive && !reduceMotion)
    }
}

/// Vorschlag des Coaches im Kopf einer Übung. Ein Tipp auf „Übernehmen“
/// trägt Gewicht und Wiederholungen in die offenen Sätze ein.
struct CoachCard: View {
    let suggestion: CoachSuggestion
    let isApplied: Bool
    let onApply: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 12) {
            CoachSymbol(isActive: !isApplied)
                .font(.title3)
                .symbolEffect(.bounce, value: isApplied)
                .frame(width: 26)

            VStack(alignment: .leading, spacing: 2) {
                Text("Coach · \(suggestion.headline)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(CoachStyle.gradient)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                HStack(spacing: 6) {
                    Text(suggestion.targetText)
                        .font(.headline)
                        .monospacedDigit()
                        .foregroundStyle(Color.primary)
                    if suggestion.action != .hold {
                        Image(systemName: suggestion.symbol)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(CoachStyle.gradient)
                    }
                }
                if let detail = suggestion.detail {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(Color.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 8)

            if isApplied {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(CoachStyle.gradient)
                    .transition(.scale.combined(with: .opacity))
                    .accessibilityLabel("Übernommen")
            } else {
                Button(action: onApply) {
                    Text("Übernehmen")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(CoachStyle.gradient, in: .capsule)
                }
                .buttonStyle(.plain)
                .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(12)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(CoachStyle.gradient)
                        .opacity(isApplied ? 0.04 : 0.10)
                }
        }
        .overlay { border }
        .sensoryFeedback(.impact(flexibility: .soft), trigger: isApplied) { _, applied in applied }
        .animation(.snappy, value: isApplied)
    }

    /// Ein langsam umlaufender Farbverlauf als Rand, solange der Vorschlag offen ist.
    private var border: some View {
        TimelineView(.animation(paused: isApplied || reduceMotion)) { timeline in
            let seconds = timeline.date.timeIntervalSinceReferenceDate
            let angle = Angle.degrees((seconds * 60).truncatingRemainder(dividingBy: 360))
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(
                    AngularGradient(colors: CoachStyle.colors, center: .center, angle: angle),
                    lineWidth: isApplied ? 0.75 : 1.5
                )
                .opacity(isApplied ? 0.35 : 1)
        }
        .allowsHitTesting(false)
    }
}

/// Zeile in der Coach-Übersicht der Analyse.
struct CoachHighlightRow: View {
    let item: CoachHighlight

    var body: some View {
        let isIncrease = item.suggestion.action == .increase
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(item.exercise.name)
                    .foregroundStyle(Color.primary)
                Text(isIncrease ? "Nächstes Mal \(item.suggestion.targetText)" : "Deload mit \(item.suggestion.targetText)")
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(Color.secondary)
            }
            Spacer()
            HStack(spacing: 4) {
                Image(systemName: item.suggestion.symbol)
                Text(isIncrease ? "Mehr Gewicht" : "Stagniert")
            }
                .font(.caption.weight(.semibold))
                .foregroundStyle(isIncrease ? AnyShapeStyle(.white) : AnyShapeStyle(Color.orange))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background {
                    if isIncrease {
                        Capsule().fill(CoachStyle.gradient)
                    } else {
                        Capsule().fill(Color.orange.opacity(0.15))
                    }
                }
        }
        .accessibilityElement(children: .combine)
    }
}
