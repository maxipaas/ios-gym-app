import SwiftUI
import SwiftData
import IronmileCore

/// Persönliche Angaben für den Kalorienrechner, gespeichert in den Einstellungen.
struct CalorieProfile: DynamicProperty {
    @AppStorage(Prefs.sex) var sexRaw = Sex.male.rawValue
    @AppStorage(Prefs.birthYear) var birthYear = Calendar.current.component(.year, from: Date()) - 30
    @AppStorage(Prefs.heightCm) var heightCm = 180.0
    @AppStorage(Prefs.activity) var activityRaw = ActivityLevel.moderate.rawValue
    @AppStorage(Prefs.goalRate) var goalRate = 0.0

    var sex: Sex { Sex(rawValue: sexRaw) ?? .male }
    var activity: ActivityLevel { ActivityLevel(rawValue: activityRaw) ?? .moderate }
    var age: Int { max(14, Calendar.current.component(.year, from: Date()) - birthYear) }

    func input(weight: Double) -> CalorieInput {
        CalorieInput(sex: sex, weight: weight, heightCm: heightCm, age: age, activity: activity, weeklyChange: goalRate)
    }

    static let goals: [Double] = [-0.75, -0.5, -0.25, 0, 0.25, 0.5]

    static func goalText(_ rate: Double) -> String {
        if rate == 0 { return "Gewicht halten" }
        let kg = KgFormat.string(abs(rate))
        return rate < 0 ? "−\(kg) kg pro Woche" : "+\(kg) kg pro Woche"
    }
}

/// Tagesbedarf, Ziel-Kalorien und Makros.
struct CalorieCalculatorView: View {
    @Query(sort: \BodyWeightEntry.date) private var entries: [BodyWeightEntry]
    @AppStorage("profile.fallbackWeight") private var fallbackWeight = 80.0
    private var profile = CalorieProfile()

    var body: some View {
        let summary = WeightTrend.summary(entries.map(\.sample))
        let weight = summary.map { ($0.trend * 10).rounded() / 10 } ?? fallbackWeight
        let result = CalorieCalculator.calculate(profile.input(weight: weight))

        List {
            Section {
                VStack(spacing: 18) {
                    VStack(spacing: 2) {
                        Text(NumberText.kcal(result.target))
                            .font(.system(size: 52, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        Text("kcal pro Tag")
                            .font(.subheadline)
                            .foregroundStyle(Color.secondary)
                    }
                    HStack {
                        MacroView(name: "Protein", grams: result.proteinGrams, color: .blue)
                        MacroView(name: "Kohlenhydrate", grams: result.carbGrams, color: .orange)
                        MacroView(name: "Fett", grams: result.fatGrams, color: .pink)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .animation(.snappy, value: result)

                LabeledContent("Grundumsatz", value: "\(NumberText.kcal(result.bmr)) kcal")
                LabeledContent("Gewicht halten", value: "\(NumberText.kcal(result.maintenance)) kcal")
                if result.adjustment != 0 {
                    LabeledContent(result.adjustment < 0 ? "Defizit" : "Überschuss", value: "\(NumberText.kcal(abs(result.adjustment))) kcal")
                }
            } footer: {
                if result.isBelowBMR {
                    Text("Das Ziel liegt unter deinem Grundumsatz. Wähle besser ein langsameres Tempo, damit du Muskeln und Leistung hältst.")
                        .foregroundStyle(.orange)
                }
            }
            .monospacedDigit()

            Section {
                Picker("Ziel", selection: profile.$goalRate) {
                    ForEach(CalorieProfile.goals, id: \.self) { Text(CalorieProfile.goalText($0)).tag($0) }
                }
                if let rate = summary?.weeklyRate {
                    LabeledContent("Dein aktuelles Tempo", value: "\(NumberText.signed(rate)) kg pro Woche")
                }
            } footer: {
                Text("Beim Abnehmen sind 0,5–1 % des Körpergewichts pro Woche gut, damit die Kraft bleibt. Zum Muskelaufbau reicht ein kleiner Überschuss.")
            }

            Section {
                Picker("Geschlecht", selection: profile.$sexRaw) {
                    ForEach(Sex.allCases) { Text($0.displayName).tag($0.rawValue) }
                }
                Stepper("Alter: \(profile.age) Jahre", value: Binding(
                    get: { profile.age },
                    set: { profile.birthYear = Calendar.current.component(.year, from: Date()) - $0 }
                ), in: 14...100)
                Stepper("Größe: \(Int(profile.heightCm)) cm", value: profile.$heightCm, in: 120...230, step: 1)
                if summary != nil {
                    LabeledContent("Gewicht", value: "\(NumberText.oneDecimal(weight)) kg (Trend)")
                } else {
                    Stepper("Gewicht: \(KgFormat.string(fallbackWeight)) kg", value: $fallbackWeight, in: 35...250, step: 0.5)
                }
                Picker("Aktivität", selection: profile.$activityRaw) {
                    ForEach(ActivityLevel.allCases) { level in
                        VStack(alignment: .leading) {
                            Text(level.displayName)
                            Text(level.detail).font(.caption).foregroundStyle(Color.secondary)
                        }
                        .tag(level.rawValue)
                    }
                }
                .pickerStyle(.navigationLink)
            } header: {
                Text("Deine Angaben")
            } footer: {
                Text("Schätzung nach Mifflin-St Jeor. Der echte Bedarf kann um etwa 10 % abweichen. Beobachte deinen Gewichtstrend 2–3 Wochen und passe dann an.")
            }
        }
        .navigationTitle("Kalorienbedarf")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct MacroView: View {
    let name: String
    let grams: Double
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            Capsule()
                .fill(color)
                .frame(width: 24, height: 4)
            Text("\(Int(grams.rounded())) g")
                .font(.headline)
                .fontDesign(.rounded)
                .monospacedDigit()
            Text(name)
                .font(.caption)
                .foregroundStyle(Color.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
