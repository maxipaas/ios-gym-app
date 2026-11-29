import SwiftUI
import UIKit
import IronmileCore

/// Zahlenfeld, das während der Eingabe sofort speichert (auch "82,5" mit Komma).
/// SwiftUIs `TextField(value:format:)` übernimmt Werte erst beim Verlassen des Felds;
/// im Gym wird aber direkt danach der Haken getippt.
struct NumberField: View {
    let placeholder: String
    @Binding var value: Double
    var allowsDecimal = true

    @State private var text = ""

    var body: some View {
        TextField(placeholder, text: $text)
            .keyboardType(allowsDecimal ? .decimalPad : .numberPad)
            .multilineTextAlignment(.center)
            .monospacedDigit()
            .onAppear { text = Self.format(value) }
            .onChange(of: text) { _, newText in
                if newText.isEmpty {
                    if value != 0 { value = 0 }
                } else if let parsed = Self.parse(newText), parsed != value {
                    value = parsed
                }
            }
            .onChange(of: value) { _, newValue in
                if Self.parse(text) ?? 0 != newValue {
                    text = Self.format(newValue)
                }
            }
    }

    static func format(_ value: Double) -> String {
        value == 0 ? "" : KgFormat.string(value)
    }

    static func parse(_ text: String) -> Double? {
        Double(text.replacingOccurrences(of: ",", with: "."))
    }
}

extension Binding where Value == Int {
    /// Int-Wert als Double, für `NumberField`.
    var asDouble: Binding<Double> {
        Binding<Double>(
            get: { Double(wrappedValue) },
            set: { wrappedValue = Int($0.rounded()) }
        )
    }
}

@MainActor
func hideKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}

/// Kennzahl im Stil der Systemapps: kleine graue Beschriftung, darunter der Wert.
struct StatView: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.weight(.semibold))
                .fontDesign(.rounded)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

enum DateText {
    static func day(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }

    static func shortDay(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated).year())
    }

    static func month(_ date: Date) -> String {
        date.formatted(.dateTime.month(.wide).year())
    }

    static func duration(_ seconds: TimeInterval) -> String {
        let minutes = Int(seconds / 60)
        return minutes >= 60 ? "\(minutes / 60) h \(minutes % 60) min" : "\(minutes) min"
    }
}
