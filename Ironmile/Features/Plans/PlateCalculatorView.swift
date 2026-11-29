import SwiftUI
import IronmileCore

/// Welche Scheiben gehören auf jede Seite der Stange?
struct PlateCalculatorView: View {
    let initialWeight: Double

    @Environment(\.dismiss) private var dismiss
    @AppStorage(Prefs.barWeight) private var barWeight = 20.0
    @AppStorage(Prefs.availablePlates) private var platesText = Prefs.defaultPlates
    @State private var weight = 0.0

    var body: some View {
        let plates = Prefs.plates(from: platesText)
        let loadout = PlateCalculator.loadout(target: weight, bar: barWeight, plates: plates)

        NavigationStack {
            List {
                Section {
                    VStack(spacing: 14) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            NumberField(placeholder: "0", value: $weight)
                                .font(.system(size: 52, weight: .semibold, design: .rounded))
                                .fixedSize()
                            Text("kg")
                                .font(.title2)
                                .foregroundStyle(Color.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        HStack {
                        ForEach([-5.0, -2.5, 2.5, 5.0], id: \.self) { delta in
                            Button(delta > 0 ? "+\(KgFormat.string(delta))" : "−\(KgFormat.string(-delta))") {
                                weight = max(barWeight, weight + delta)
                            }
                            .buttonStyle(.bordered)
                            .buttonBorderShape(.capsule)
                            .frame(maxWidth: .infinity)
                        }
                        }
                    }
                    .padding(.vertical, 6)
                }

                Section {
                    BarbellView(plates: loadout.perSide)
                        .frame(height: 130)
                        .listRowInsets(EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16))
                } footer: {
                    if abs(loadout.remainder) > 0.001 && weight > barWeight {
                        Text("Mit deinen Scheiben genau nicht möglich. Nächstes Gewicht: \(KgFormat.string(loadout.achievedTotal)) kg.")
                    }
                }

                Section("Pro Seite") {
                    if loadout.perSide.isEmpty {
                        Text(weight <= barWeight ? "Nur die Stange (\(KgFormat.string(barWeight)) kg)" : "–")
                            .foregroundStyle(Color.secondary)
                    } else {
                        ForEach(grouped(loadout.perSide), id: \.plate) { item in
                            LabeledContent("\(KgFormat.string(item.plate)) kg", value: "× \(item.count)")
                                .monospacedDigit()
                        }
                    }
                }
            }
            .navigationTitle("Scheiben-Rechner")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Fertig") { hideKeyboard() }
                }
            }
            .onAppear { weight = max(initialWeight, barWeight) }
        }
    }

    private func grouped(_ plates: [Double]) -> [(plate: Double, count: Int)] {
        var result: [(plate: Double, count: Int)] = []
        for plate in plates {
            if let last = result.last, last.plate == plate {
                result[result.count - 1].count += 1
            } else {
                result.append((plate, 1))
            }
        }
        return result
    }
}

/// Schematische Stange mit Scheiben einer Seite, größte innen.
private struct BarbellView: View {
    let plates: [Double]

    var body: some View {
        GeometryReader { geo in
            let height = geo.size.height
            HStack(spacing: 2) {
                Spacer(minLength: 0)
                // Griffbereich und Anschlag
                Capsule()
                    .fill(Color(.systemGray3))
                    .frame(width: 90, height: 8)
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color(.systemGray2))
                    .frame(width: 8, height: 26)
                ForEach(Array(plates.enumerated()), id: \.offset) { _, plate in
                    PlateShape(plate: plate, maxHeight: height)
                }
                // Hülse
                Capsule()
                    .fill(Color(.systemGray3))
                    .frame(width: 30, height: 12)
                Spacer(minLength: 0)
            }
            .frame(maxHeight: .infinity)
            .accessibilityElement()
            .accessibilityLabel(plates.isEmpty ? "Leere Stange" : "Pro Seite: " + plates.map { "\(KgFormat.string($0)) kg" }.joined(separator: ", "))
        }
    }
}

/// Eine Scheibe: größer und dunkler, je schwerer.
private struct PlateShape: View {
    let plate: Double
    let maxHeight: CGFloat

    var body: some View {
        let share: Double = min(plate / 25, 1)
        let opacity: Double = 0.35 + 0.65 * share
        let plateHeight: CGFloat = max(30, maxHeight * CGFloat(0.35 + 0.65 * share))
        let width: CGFloat = plate >= 10 ? 14 : 10
        RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(Color.primary.opacity(opacity))
            .frame(width: width, height: plateHeight)
            .overlay {
                Text(KgFormat.string(plate))
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(Color(.systemBackground))
                    .rotationEffect(.degrees(-90))
                    .fixedSize()
            }
    }
}
