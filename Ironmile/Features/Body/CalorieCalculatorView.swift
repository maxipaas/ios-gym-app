import SwiftUI
import SwiftData
import IronmileCore

/// Persönliche Angaben für den Kalorienrechner, gespeichert in den Einstellungen.
/// Gefüllt wird sie im geführten Ablauf (`CalorieSetupView`).
struct CalorieProfile: DynamicProperty {
    @AppStorage(Prefs.sex) var sexRaw = Sex.male.rawValue
    @AppStorage(Prefs.birthYear) var birthYear = Calendar.current.component(.year, from: Date()) - 30
    @AppStorage(Prefs.heightCm) var heightCm = 180.0
    @AppStorage(Prefs.fallbackWeight) var fallbackWeight = 80.0
    /// Körperfett in Prozent, 0 = unbekannt.
    @AppStorage(Prefs.bodyFat) var bodyFat = 0.0
    @AppStorage(Prefs.dailyActivity) var dailyRaw = DailyActivity.mixed.rawValue
    @AppStorage(Prefs.strengthSessions) var strengthSessions = 3
    @AppStorage(Prefs.strengthMinutes) var strengthMinutes = 60
    @AppStorage(Prefs.runKm) var runKm = 0.0
    @AppStorage(Prefs.goalRate) var goalRate = 0.0
    @AppStorage(Prefs.calorieSetupDone) var isSetUp = false

    var sex: Sex { Sex(rawValue: sexRaw) ?? .male }
    var daily: DailyActivity { DailyActivity(rawValue: dailyRaw) ?? .mixed }
    var age: Int { max(14, Calendar.current.component(.year, from: Date()) - birthYear) }

    /// Mit Gewichtsverlauf zählt der Trend, sonst das im Rechner angegebene Gewicht.
    func weight(from entries: [BodyWeightEntry]) -> Double {
        WeightTrend.summary(entries.map(\.sample)).map { ($0.trend * 10).rounded() / 10 } ?? fallbackWeight
    }

    func energy(weight: Double) -> EnergyProfile {
        EnergyProfile(
            sex: sex, age: age, heightCm: heightCm, weight: weight,
            bodyFatPercent: bodyFat > 0 ? bodyFat : nil,
            daily: daily,
            strengthSessionsPerWeek: strengthSessions,
            strengthMinutesPerSession: strengthMinutes,
            runKmPerWeek: runKm,
            weeklyChange: goalRate
        )
    }

    static let loseRates: [Double] = [-0.25, -0.5, -0.75]
    static let gainRates: [Double] = [0.25, 0.5]
    static let goals: [Double] = [-0.75, -0.5, -0.25, 0, 0.25, 0.5]

    static func goalText(_ rate: Double) -> String {
        if rate == 0 { return "Gewicht halten" }
        let kg = KgFormat.string(abs(rate))
        return rate < 0 ? "−\(kg) kg pro Woche" : "+\(kg) kg pro Woche"
    }
}

/// Einstieg zum Kalorienrechner: lädt zum geführten Ablauf ein, solange er nicht
/// durchlaufen ist, danach zeigt die Zeile das Tagesziel und führt zur Ergebnisseite.
struct CalorieEntryRow: View {
    @Query(sort: \BodyWeightEntry.date) private var entries: [BodyWeightEntry]
    private var profile = CalorieProfile()
    @State private var showingSetup = false

    var body: some View {
        Group {
            if profile.isSetUp {
                let breakdown = CalorieCalculator.calculate(profile.energy(weight: profile.weight(from: entries)))
                NavigationLink {
                    CalorieCalculatorView()
                } label: {
                    LabeledContent("Kalorienbedarf") {
                        Text("\(NumberText.kcal(breakdown.result.target)) kcal")
                            .monospacedDigit()
                    }
                    .foregroundStyle(Color.primary)
                }
            } else {
                Button {
                    showingSetup = true
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(Brand.gradient, in: .rect(cornerRadius: 12, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Kalorienbedarf berechnen")
                                .font(.headline)
                                .foregroundStyle(Color.primary)
                            Text("9 kurze Fragen, dann kennst du deinen Bedarf")
                                .font(.subheadline)
                                .foregroundStyle(Color.secondary)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.vertical, 6)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .fullScreenCover(isPresented: $showingSetup) {
            CalorieSetupView()
        }
    }
}

/// Ergebnis des Kalorienrechners: Ziel, Aufschlüsselung, Makros und die Angaben.
struct CalorieCalculatorView: View {
    @Query(sort: \BodyWeightEntry.date) private var entries: [BodyWeightEntry]
    private var profile = CalorieProfile()
    @State private var showingSetup = false

    var body: some View {
        let weight = profile.weight(from: entries)
        let summary = WeightTrend.summary(entries.map(\.sample))
        let breakdown = CalorieCalculator.calculate(profile.energy(weight: weight))
        let result = breakdown.result

        List {
            Group {
                Section {
                    CalorieHero(result: result, goalRate: profile.goalRate)
                        .padding(.vertical, 10)
                } footer: {
                    if result.isBelowBMR {
                        Text("Das Ziel liegt unter deinem Grundumsatz. Wähle besser ein langsameres Tempo, damit du Muskeln und Leistung hältst.")
                            .foregroundStyle(.orange)
                    }
                }

                Section("So setzt er sich zusammen") {
                    EnergyBreakdownView(breakdown: breakdown)
                        .padding(.vertical, 6)
                }

                Section {
                    Picker("Ziel", selection: profile.$goalRate) {
                        ForEach(CalorieProfile.goals, id: \.self) { Text(CalorieProfile.goalText($0)).tag($0) }
                    }
                    if let rate = summary?.weeklyRate {
                        LabeledContent("Dein aktuelles Tempo", value: "\(NumberText.signed(rate)) kg pro Woche")
                            .monospacedDigit()
                    }
                } footer: {
                    Text("Beim Abnehmen sind 0,5–1 % des Körpergewichts pro Woche gut, damit die Kraft bleibt. Zum Muskelaufbau reicht ein kleiner Überschuss.")
                }

                Section {
                    LabeledContent("Geschlecht", value: profile.sex.displayName)
                    LabeledContent("Alter", value: "\(profile.age) Jahre")
                    LabeledContent("Größe", value: "\(Int(profile.heightCm)) cm")
                    LabeledContent("Gewicht", value: "\(NumberText.oneDecimal(weight)) kg" + (summary != nil ? " (Trend)" : ""))
                    LabeledContent("Körperfett", value: profile.bodyFat > 0 ? "\(Int(profile.bodyFat)) %" : "nicht angegeben")
                    LabeledContent("Alltag", value: profile.daily.displayName)
                    LabeledContent("Krafttraining", value: profile.strengthSessions == 0 ? "keins" : "\(profile.strengthSessions) × \(profile.strengthMinutes) min pro Woche")
                    LabeledContent("Laufen", value: profile.runKm == 0 ? "keins" : "\(Int(profile.runKm)) km pro Woche")
                    Button {
                        showingSetup = true
                    } label: {
                        Label("Neu berechnen", systemImage: "arrow.clockwise")
                    }
                } header: {
                    Text("Deine Angaben")
                } footer: {
                    Text(breakdown.usesLeanMass
                         ? "Grundumsatz nach Katch-McArdle aus deiner fettfreien Masse. Der echte Bedarf kann um etwa 10 % abweichen. Beobachte deinen Gewichtstrend 2–3 Wochen und passe dann an."
                         : "Grundumsatz nach Mifflin-St Jeor. Der echte Bedarf kann um etwa 10 % abweichen. Beobachte deinen Gewichtstrend 2–3 Wochen und passe dann an.")
                }
                .monospacedDigit()
            }
            .glassRows()
        }
        .glassListBackground()
        .navigationTitle("Kalorienbedarf")
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $showingSetup) {
            CalorieSetupView()
        }
    }
}

/// Großes Tagesziel mit Makros.
struct CalorieHero: View {
    let result: CalorieResult
    let goalRate: Double
    var animatedTarget: Double?

    var body: some View {
        VStack(spacing: 20) {
            VStack(spacing: 2) {
                Text(NumberText.kcal(animatedTarget ?? result.target))
                    .font(.system(size: 60, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: animatedTarget ?? result.target))
                Text("kcal pro Tag · \(CalorieProfile.goalText(goalRate))")
                    .font(.subheadline)
                    .foregroundStyle(Color.secondary)
            }
            HStack {
                MacroView(name: "Protein", grams: result.proteinGrams, color: Brand.blue)
                MacroView(name: "Kohlenhydrate", grams: result.carbGrams, color: .orange)
                MacroView(name: "Fett", grams: result.fatGrams, color: .pink)
            }
        }
        .frame(maxWidth: .infinity)
        .animation(.snappy, value: result)
    }
}

/// Gesamtumsatz als gestapelter Balken: Grundumsatz, Alltag, Training, dazu Defizit oder Überschuss.
struct EnergyBreakdownView: View {
    let breakdown: EnergyBreakdown

    private var parts: [(name: String, value: Double, color: Color)] {
        var parts: [(String, Double, Color)] = [
            ("Grundumsatz", breakdown.bmr, Brand.blue),
            ("Alltag", breakdown.daily, Color.teal),
        ]
        if breakdown.strength > 0 { parts.append(("Krafttraining", breakdown.strength, Brand.green)) }
        if breakdown.running > 0 { parts.append(("Laufen", breakdown.running, Color.mint)) }
        return parts
    }

    var body: some View {
        let total = max(1, breakdown.maintenance)
        VStack(alignment: .leading, spacing: 14) {
            GeometryReader { proxy in
                HStack(spacing: 3) {
                    ForEach(parts, id: \.name) { part in
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(part.color)
                            .frame(width: max(4, (proxy.size.width - CGFloat(parts.count - 1) * 3) * part.value / total))
                    }
                }
            }
            .frame(height: 12)
            .accessibilityHidden(true)

            VStack(spacing: 8) {
                ForEach(parts, id: \.name) { part in
                    HStack(spacing: 10) {
                        Circle().fill(part.color).frame(width: 8, height: 8)
                        Text(part.name)
                        Spacer()
                        Text("\(NumberText.kcal(part.value)) kcal")
                            .foregroundStyle(Color.secondary)
                    }
                }
                Divider()
                HStack {
                    Text("Gesamtumsatz").fontWeight(.semibold)
                    Spacer()
                    Text("\(NumberText.kcal(breakdown.maintenance)) kcal").fontWeight(.semibold)
                }
                let adjustment = breakdown.result.adjustment
                if adjustment != 0 {
                    HStack {
                        Text(adjustment < 0 ? "Defizit für dein Ziel" : "Überschuss für dein Ziel")
                        Spacer()
                        Text("\(adjustment < 0 ? "−" : "+")\(NumberText.kcal(abs(adjustment))) kcal")
                            .foregroundStyle(adjustment < 0 ? Color.orange : Brand.green)
                    }
                }
            }
            .font(.subheadline)
            .monospacedDigit()
        }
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
                .contentTransition(.numericText())
            Text(name)
                .font(.caption)
                .foregroundStyle(Color.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
