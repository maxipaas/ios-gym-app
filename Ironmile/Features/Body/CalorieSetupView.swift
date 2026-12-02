import SwiftUI
import SwiftData
import IronmileCore

/// Geführter Kalorienrechner: eine Frage pro Bildschirm, am Ende das Ergebnis.
/// Gespeichert wird erst mit „Fertig“, Abbrechen lässt die alten Angaben stehen.
struct CalorieSetupView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \BodyWeightEntry.date) private var weights: [BodyWeightEntry]
    @Query private var sessions: [WorkoutSession]
    @Query private var runs: [Run]
    private var profile = CalorieProfile()

    @State private var step: Step = .intro
    @State private var forward = true
    @State private var draft = Draft()
    @State private var loaded = false
    @State private var shownTarget: Double = 0

    enum Step: Int, CaseIterable, Comparable {
        case intro, sex, age, height, weight, bodyFat, daily, strength, running, goal, calculating, result

        static func < (lhs: Step, rhs: Step) -> Bool { lhs.rawValue < rhs.rawValue }

        /// Fragen, die im Fortschrittsbalken zählen.
        static let questions: [Step] = [.sex, .age, .height, .weight, .bodyFat, .daily, .strength, .running, .goal]
    }

    enum Goal: CaseIterable { case lose, keep, gain }

    struct Draft {
        var sex: Sex = .male
        var age = 30
        var heightCm = 180
        var weight = 80.0
        var knowsBodyFat = false
        var bodyFat = 18.0
        var daily: DailyActivity = .mixed
        var sessions = 3
        var minutes = 60
        var runKm = 0.0
        var goal: Goal = .keep
        var rate = -0.5

        var weeklyChange: Double {
            switch goal {
            case .lose: rate < 0 ? rate : -0.5
            case .keep: 0
            case .gain: rate > 0 ? rate : 0.25
            }
        }
    }

    // MARK: - Daten

    private var trendWeight: Double? {
        WeightTrend.summary(weights.map(\.sample)).map { ($0.trend * 10).rounded() / 10 }
    }

    private var recentWindow: Date { Calendar.current.date(byAdding: .day, value: -28, to: Date()) ?? Date() }

    /// Krafttrainings der letzten 4 Wochen: Anzahl pro Woche und typische Dauer.
    private var loggedStrength: (sessions: Int, minutes: Int)? {
        let recent = sessions.filter { $0.isFinished && $0.startedAt >= recentWindow }
        guard !recent.isEmpty else { return nil }
        let perWeek = Int((Double(recent.count) / 4).rounded())
        let averageMinutes = recent.map(\.duration).reduce(0, +) / Double(recent.count) / 60
        let minutes = Self.durations.min { abs(Double($0) - averageMinutes) < abs(Double($1) - averageMinutes) } ?? 60
        return (min(7, max(1, perWeek)), minutes)
    }

    /// Gelaufene Kilometer pro Woche, gemittelt über 4 Wochen.
    private var loggedRunKm: Double? {
        let recent = runs.filter { $0.isFinished && $0.startedAt >= recentWindow }
        guard !recent.isEmpty else { return nil }
        return (recent.map(\.distance).reduce(0, +) / 1000 / 4).rounded()
    }

    static let durations = [30, 45, 60, 75, 90, 120]

    private var energy: EnergyProfile {
        EnergyProfile(
            sex: draft.sex, age: draft.age, heightCm: Double(draft.heightCm), weight: draft.weight,
            bodyFatPercent: draft.knowsBodyFat ? draft.bodyFat : nil,
            daily: draft.daily,
            strengthSessionsPerWeek: draft.sessions,
            strengthMinutesPerSession: draft.minutes,
            runKmPerWeek: draft.runKm,
            weeklyChange: draft.weeklyChange
        )
    }

    // MARK: - Aufbau

    var body: some View {
        VStack(spacing: 0) {
            topBar
                .padding(.horizontal, 16)
                .padding(.top, 8)

            ZStack {
                stepContent(step)
                    .id(step)
                    .transition(.asymmetric(
                        insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                        removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)
                    ))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .clipped()

            bottomButton
                .padding(.horizontal, 24)
                .padding(.bottom, 12)
        }
        .background { AmbientBackground() }
        .sensoryFeedback(.selection, trigger: step)
        .onAppear(perform: load)
    }

    private var topBar: some View {
        HStack(spacing: 14) {
            CircleIconButton(systemName: "chevron.left", label: "Zurück") { go(-1) }
                .opacity(canGoBack ? 1 : 0)
                .disabled(!canGoBack)

            if let index = Step.questions.firstIndex(of: step) {
                ProgressCapsule(fraction: Double(index + 1) / Double(Step.questions.count))
                    .frame(maxWidth: .infinity)
            } else {
                Spacer()
            }

            CircleIconButton(systemName: "xmark", label: "Schließen") { dismiss() }
        }
        .frame(height: 44)
    }

    private var canGoBack: Bool { step > .intro && step < .calculating }

    @ViewBuilder
    private var bottomButton: some View {
        switch step {
        case .calculating:
            Color.clear.frame(height: 56)
        case .intro:
            PrimaryButton(title: "Los geht’s") { go(1) }
        case .result:
            PrimaryButton(title: "Fertig") { save() }
        case .goal:
            PrimaryButton(title: "Berechnen") { go(1) }
        default:
            PrimaryButton(title: "Weiter") { go(1) }
        }
    }

    @ViewBuilder
    private func stepContent(_ step: Step) -> some View {
        switch step {
        case .intro: intro
        case .sex: sexStep
        case .age: ageStep
        case .height: heightStep
        case .weight: weightStep
        case .bodyFat: bodyFatStep
        case .daily: dailyStep
        case .strength: strengthStep
        case .running: runningStep
        case .goal: goalStep
        case .calculating: calculating
        case .result: resultStep
        }
    }

    // MARK: - Schritte

    private var intro: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(systemName: "flame.fill")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 96, height: 96)
                .background(Brand.gradient, in: .rect(cornerRadius: 28, style: .continuous))
                .shadow(color: Brand.blue.opacity(0.35), radius: 24, y: 8)
                .padding(.bottom, 10)
            Text("Wie viel brauchst du wirklich?")
                .font(.largeTitle.weight(.bold))
                .fontDesign(.rounded)
                .multilineTextAlignment(.center)
            Text("Wir gehen in 9 kurzen Fragen deinen Körper, deinen Alltag und dein Training durch. Daraus rechnen wir deinen Grundumsatz, deinen Gesamtumsatz und dein Tagesziel aus.")
                .font(.body)
                .foregroundStyle(Color.secondary)
                .multilineTextAlignment(.center)
            HStack(spacing: 18) {
                IntroFact(icon: "clock", text: "1 Minute")
                IntroFact(icon: "iphone", text: "Bleibt auf dem Gerät")
            }
            .padding(.top, 6)
            Spacer()
            Spacer()
        }
        .padding(.horizontal, 28)
    }

    private var sexStep: some View {
        StepPage(title: "Dein Geschlecht", subtitle: "Männer und Frauen haben bei gleichem Gewicht einen unterschiedlichen Grundumsatz.") {
            VStack(spacing: 12) {
                ForEach(Sex.allCases) { sex in
                    ChoiceCard(
                        icon: sex == .male ? "figure.stand" : "figure.stand.dress",
                        title: sex.displayName,
                        isSelected: draft.sex == sex
                    ) { draft.sex = sex }
                }
            }
        }
    }

    private var ageStep: some View {
        StepPage(title: "Wie alt bist du?", subtitle: "Mit dem Alter sinkt der Grundumsatz leicht.") {
            Picker("Alter", selection: $draft.age) {
                ForEach(14...90, id: \.self) { Text("\($0) Jahre").tag($0) }
            }
            .pickerStyle(.wheel)
            .frame(maxWidth: .infinity)
        }
    }

    private var heightStep: some View {
        StepPage(title: "Wie groß bist du?", subtitle: "Größe und Gewicht bestimmen zusammen, wie viel Energie dein Körper in Ruhe braucht.") {
            Picker("Größe", selection: $draft.heightCm) {
                ForEach(130...220, id: \.self) { Text("\($0) cm").tag($0) }
            }
            .pickerStyle(.wheel)
            .frame(maxWidth: .infinity)
        }
    }

    private var weightStep: some View {
        StepPage(title: "Was wiegst du?", subtitle: trendWeight == nil
                 ? "Am besten morgens nüchtern gewogen."
                 : "Aus deinem Gewichtsverlauf übernommen. Der Rechner nutzt später immer deinen aktuellen Trend.") {
            if let trendWeight {
                BigValue(value: NumberText.oneDecimal(trendWeight), unit: "kg")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 30)
            } else {
                Picker("Gewicht", selection: $draft.weight) {
                    ForEach(Array(stride(from: 35.0, through: 220.0, by: 0.5)), id: \.self) {
                        Text("\(KgFormat.string($0)) kg").tag($0)
                    }
                }
                .pickerStyle(.wheel)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var bodyFatStep: some View {
        StepPage(title: "Kennst du deinen Körperfettanteil?", subtitle: "Optional. Wenn ja, rechnen wir mit deiner fettfreien Masse – das ist für Trainierte genauer.") {
            VStack(spacing: 12) {
                ChoiceCard(icon: "questionmark", title: "Weiß ich nicht", detail: "Kein Problem, dann schätzen wir über Größe und Alter.", isSelected: !draft.knowsBodyFat) {
                    draft.knowsBodyFat = false
                }
                ChoiceCard(icon: "percent", title: "Ja, ungefähr", detail: "Von einer Körperfettwaage, Caliper-Messung oder einem DEXA-Scan.", isSelected: draft.knowsBodyFat) {
                    draft.knowsBodyFat = true
                }
                if draft.knowsBodyFat {
                    VStack(spacing: 6) {
                        BigValue(value: "\(Int(draft.bodyFat))", unit: "%")
                        Slider(value: $draft.bodyFat, in: 5...50, step: 1)
                            .tint(Brand.blue)
                    }
                    .padding(.top, 10)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .animation(.snappy, value: draft.knowsBodyFat)
        }
    }

    private var dailyStep: some View {
        StepPage(title: "Wie sieht dein Alltag aus?", subtitle: "Ohne Sport. Gemeint sind Arbeit, Wege und alles, was du sonst so machst.") {
            VStack(spacing: 10) {
                ForEach(DailyActivity.allCases) { level in
                    ChoiceCard(icon: Self.icon(for: level), title: level.displayName, detail: level.detail, isSelected: draft.daily == level) {
                        draft.daily = level
                    }
                }
            }
        }
    }

    private var strengthStep: some View {
        StepPage(title: "Wie oft trainierst du Kraft?", subtitle: "Pro Woche, im Durchschnitt.") {
            VStack(alignment: .leading, spacing: 22) {
                if loggedStrength != nil {
                    PrefillNote(text: "Aus deinen Trainings der letzten 4 Wochen vorausgefüllt")
                }
                ChipRow(values: Array(0...7), selection: $draft.sessions) { "\($0)" }
                if draft.sessions > 0 {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Wie lange dauert ein Training?")
                            .font(.headline)
                        ChipRow(values: Self.durations, selection: $draft.minutes) { "\($0)′" }
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .animation(.snappy, value: draft.sessions > 0)
        }
    }

    private var runningStep: some View {
        StepPage(title: "Wie viel läufst du?", subtitle: "Kilometer pro Woche. Gemeint ist Joggen, kein Spazierengehen.") {
            VStack(spacing: 14) {
                if loggedRunKm != nil {
                    PrefillNote(text: "Aus deinen Läufen der letzten 4 Wochen vorausgefüllt")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                BigValue(value: "\(Int(draft.runKm))", unit: "km")
                    .padding(.top, 8)
                Slider(value: $draft.runKm, in: 0...100, step: 1)
                    .tint(Brand.green)
                HStack {
                    Text("Gar nicht")
                    Spacer()
                    Text("100 km")
                }
                .font(.caption)
                .foregroundStyle(Color.secondary)
            }
        }
    }

    private var goalStep: some View {
        StepPage(title: "Was ist dein Ziel?", subtitle: "Danach richtet sich, ob du ein Defizit oder einen kleinen Überschuss bekommst.") {
            VStack(alignment: .leading, spacing: 10) {
                ChoiceCard(icon: "arrow.down.right", title: "Abnehmen", detail: "Fett verlieren, Kraft halten", isSelected: draft.goal == .lose) {
                    draft.goal = .lose
                    if draft.rate >= 0 { draft.rate = -0.5 }
                }
                ChoiceCard(icon: "equal", title: "Gewicht halten", detail: "Fit bleiben, Körper formen", isSelected: draft.goal == .keep) {
                    draft.goal = .keep
                }
                ChoiceCard(icon: "arrow.up.right", title: "Muskeln aufbauen", detail: "Mit wenig Fett zunehmen", isSelected: draft.goal == .gain) {
                    draft.goal = .gain
                    if draft.rate <= 0 { draft.rate = 0.25 }
                }
                if draft.goal != .keep {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Wie schnell?")
                            .font(.headline)
                        ChipRow(values: draft.goal == .lose ? CalorieProfile.loseRates : CalorieProfile.gainRates, selection: $draft.rate) {
                            "\(KgFormat.string(abs($0))) kg"
                        }
                        Text("pro Woche")
                            .font(.caption)
                            .foregroundStyle(Color.secondary)
                    }
                    .padding(.top, 10)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .animation(.snappy, value: draft.goal)
        }
    }

    private var calculating: some View {
        VStack(spacing: 22) {
            Spacer()
            CalculatingRing()
                .frame(width: 84, height: 84)
            Text("Wir rechnen …")
                .font(.title2.weight(.semibold))
                .fontDesign(.rounded)
            Text("Grundumsatz, Alltag und Training")
                .foregroundStyle(Color.secondary)
            Spacer()
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .task {
            try? await Task.sleep(for: .seconds(1.4))
            go(1)
        }
    }

    private var resultStep: some View {
        let breakdown = CalorieCalculator.calculate(energy)
        return ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(spacing: 6) {
                    Text("Dein Tagesziel")
                        .font(.headline)
                        .foregroundStyle(Color.secondary)
                    CalorieHero(result: breakdown.result, goalRate: draft.weeklyChange, animatedTarget: shownTarget)
                }
                .padding(.top, 12)

                VStack(alignment: .leading, spacing: 12) {
                    Text("So setzt er sich zusammen")
                        .font(.headline)
                    EnergyBreakdownView(breakdown: breakdown)
                        .padding(18)
                        .background(Color.primary.opacity(0.06), in: .rect(cornerRadius: 22, style: .continuous))
                }

                if breakdown.result.isBelowBMR {
                    Text("Das Ziel liegt unter deinem Grundumsatz. Wähle besser ein langsameres Tempo, damit du Muskeln und Leistung hältst.")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }

                Text("Das ist eine Schätzung, der echte Bedarf kann um etwa 10 % abweichen. Trag regelmäßig dein Gewicht ein: Nach 2–3 Wochen siehst du am Trend, ob du nachjustieren solltest.")
                    .font(.footnote)
                    .foregroundStyle(Color.secondary)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 20)
        }
        .scrollIndicators(.hidden)
        .task {
            shownTarget = 0
            try? await Task.sleep(for: .milliseconds(150))
            withAnimation(.smooth(duration: 1.1)) { shownTarget = breakdown.result.target }
        }
        .sensoryFeedback(.success, trigger: shownTarget > 0)
    }

    // MARK: - Ablauf

    private func go(_ offset: Int) {
        hideKeyboard()
        guard let next = Step(rawValue: step.rawValue + offset) else { return }
        forward = offset > 0
        withAnimation(.smooth(duration: 0.38)) { step = next }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        draft.sex = profile.sex
        draft.age = profile.age
        draft.heightCm = Int(profile.heightCm)
        draft.weight = trendWeight ?? (profile.fallbackWeight * 2).rounded() / 2
        draft.knowsBodyFat = profile.bodyFat > 0
        if profile.bodyFat > 0 { draft.bodyFat = profile.bodyFat }
        draft.daily = profile.daily
        if let logged = loggedStrength, !profile.isSetUp {
            draft.sessions = logged.sessions
            draft.minutes = logged.minutes
        } else {
            draft.sessions = profile.strengthSessions
            draft.minutes = profile.strengthMinutes
        }
        draft.runKm = (!profile.isSetUp ? loggedRunKm : nil) ?? profile.runKm
        draft.goal = profile.goalRate < 0 ? .lose : (profile.goalRate > 0 ? .gain : .keep)
        draft.rate = profile.goalRate == 0 ? -0.5 : profile.goalRate
    }

    private func save() {
        profile.sexRaw = draft.sex.rawValue
        profile.birthYear = Calendar.current.component(.year, from: Date()) - draft.age
        profile.heightCm = Double(draft.heightCm)
        if trendWeight == nil { profile.fallbackWeight = draft.weight }
        profile.bodyFat = draft.knowsBodyFat ? draft.bodyFat : 0
        profile.dailyRaw = draft.daily.rawValue
        profile.strengthSessions = draft.sessions
        profile.strengthMinutes = draft.minutes
        profile.runKm = draft.runKm
        profile.goalRate = draft.weeklyChange
        profile.isSetUp = true
        dismiss()
    }

    private static func icon(for level: DailyActivity) -> String {
        switch level {
        case .desk: "desktopcomputer"
        case .mixed: "figure.walk"
        case .onFeet: "figure.walk.motion"
        case .physical: "hammer"
        }
    }
}

// MARK: - Bausteine

/// Gemeinsamer Aufbau einer Frage: Titel, Erklärung, Eingabe.
private struct StepPage<Content: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text(title)
                    .font(.largeTitle.weight(.bold))
                    .fontDesign(.rounded)
                    .fixedSize(horizontal: false, vertical: true)
                Text(subtitle)
                    .font(.body)
                    .foregroundStyle(Color.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                content
                    .padding(.top, 22)
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 20)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
    }
}

/// Auswahlkarte mit Symbol, Titel und optionaler Erklärung.
private struct ChoiceCard: View {
    let icon: String
    let title: String
    var detail: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(isSelected ? Color.white : Color.primary)
                    .frame(width: 40, height: 40)
                    .background(isSelected ? AnyShapeStyle(Brand.gradient) : AnyShapeStyle(Color.primary.opacity(0.08)), in: .rect(cornerRadius: 11, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                    if let detail {
                        Text(detail)
                            .font(.subheadline)
                            .foregroundStyle(Color.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                ZStack {
                    Circle().strokeBorder(Color.secondary.opacity(0.4), lineWidth: 2)
                        .opacity(isSelected ? 0 : 1)
                    Circle().fill(Brand.blue)
                        .scaleEffect(isSelected ? 1 : 0.4)
                        .opacity(isSelected ? 1 : 0)
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .heavy))
                        .foregroundStyle(.white)
                        .opacity(isSelected ? 1 : 0)
                }
                .frame(width: 24, height: 24)
            }
            .padding(14)
            .background(Color.primary.opacity(isSelected ? 0.1 : 0.05), in: .rect(cornerRadius: 20, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(isSelected ? Brand.blue.opacity(0.8) : Color.primary.opacity(0.06), lineWidth: isSelected ? 1.5 : 1)
            }
            .contentShape(.rect(cornerRadius: 20))
            .animation(.spring(duration: 0.3, bounce: 0.3), value: isSelected)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Reihe gleich breiter Auswahl-Chips.
private struct ChipRow<Value: Hashable>: View {
    let values: [Value]
    @Binding var selection: Value
    let label: (Value) -> String

    var body: some View {
        HStack(spacing: 6) {
            ForEach(values, id: \.self) { value in
                let isSelected = selection == value
                Button {
                    selection = value
                } label: {
                    Text(label(value))
                        .font(.body.weight(.semibold))
                        .fontDesign(.rounded)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(isSelected ? AnyShapeStyle(Brand.blue) : AnyShapeStyle(Color.primary.opacity(0.07)), in: .rect(cornerRadius: 14, style: .continuous))
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .animation(.snappy, value: selection)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

private struct BigValue: View {
    let value: String
    let unit: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(value)
                .font(.system(size: 64, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
            Text(unit)
                .font(.title2.weight(.semibold))
                .fontDesign(.rounded)
                .foregroundStyle(Color.secondary)
        }
        .frame(maxWidth: .infinity)
        .animation(.snappy, value: value)
    }
}

private struct PrefillNote: View {
    let text: String

    var body: some View {
        Label(text, systemImage: "sparkles")
            .font(.footnote.weight(.medium))
            .foregroundStyle(Brand.blue)
    }
}

private struct IntroFact: View {
    let icon: String
    let text: String

    var body: some View {
        Label(text, systemImage: icon)
            .font(.footnote.weight(.medium))
            .foregroundStyle(Color.secondary)
    }
}

private struct ProgressCapsule: View {
    let fraction: Double

    var body: some View {
        Capsule()
            .fill(Color.primary.opacity(0.1))
            .frame(height: 6)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule()
                        .fill(LinearGradient(colors: [Brand.blue, Brand.green], startPoint: .leading, endPoint: .trailing))
                        .frame(width: proxy.size.width * fraction)
                }
            }
            .animation(.smooth(duration: 0.4), value: fraction)
            .accessibilityLabel("Fortschritt")
            .accessibilityValue("\(Int(fraction * 100)) Prozent")
    }
}

private struct CircleIconButton: View {
    let systemName: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Color.primary)
                .frame(width: 40, height: 40)
                .background(Color.primary.opacity(0.1), in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

private struct PrimaryButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(Brand.blue, in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
    }
}

/// Drehender Ring im Markenverlauf, solange „gerechnet“ wird.
private struct CalculatingRing: View {
    @State private var spinning = false

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.1), lineWidth: 8)
            Circle()
                .trim(from: 0, to: 0.7)
                .stroke(AngularGradient(colors: [Brand.blue.opacity(0), Brand.blue, Brand.green], center: .center),
                        style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .rotationEffect(.degrees(spinning ? 360 : 0))
                .animation(.linear(duration: 0.9).repeatForever(autoreverses: false), value: spinning)
            Image(systemName: "flame.fill")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(Brand.gradient)
        }
        .onAppear { spinning = true }
        .accessibilityHidden(true)
    }
}
