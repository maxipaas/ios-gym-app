import Foundation

/// Deutsche Zahlendarstellung ohne überflüssige Nachkommastellen: 80 → "80", 82.5 → "82,5".
public enum KgFormat {
    public static func string(_ value: Double) -> String {
        let rounded2 = (value * 100).rounded() / 100
        let text: String
        if rounded2 == rounded2.rounded() {
            text = String(format: "%.0f", rounded2)
        } else if (rounded2 * 10) == (rounded2 * 10).rounded() {
            text = String(format: "%.1f", rounded2)
        } else {
            text = String(format: "%.2f", rounded2)
        }
        return text.replacingOccurrences(of: ".", with: ",")
    }

    /// "80 × 8" bzw. "× 12" bei Körpergewicht.
    public static func set(weight: Double, reps: Int) -> String {
        weight > 0 ? "\(string(weight)) × \(reps)" : "× \(reps)"
    }

    /// Großes Volumen kompakt: 12500 → "12,5 t", 850 → "850 kg".
    public static func volume(_ kg: Double) -> String {
        kg >= 1000 ? "\(string((kg / 100).rounded() / 10)) t" : "\(string(kg.rounded())) kg"
    }
}
