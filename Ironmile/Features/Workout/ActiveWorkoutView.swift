import SwiftUI
import SwiftData
import IronmileCore

/// Laufendes Training bzw. Bearbeiten eines abgeschlossenen Trainings.
struct ActiveWorkoutView: View {
    enum Mode { case live, edit }

    @Bindable var session: WorkoutSession
    var mode: Mode = .live

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(RestTimer.self) private var restTimer
    @State private var showingPicker = false
    @State private var showingFinish = false
    @State private var plateWeight: PlateRequest?
    @State private var recordToast: RecordToast?

    var body: some View {
        NavigationStack {
            List {
                headerSection

                let entries = session.sortedEntries
                if entries.isEmpty {
                    emptyState
                }
                ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                    EntrySection(
                        entry: entry,
                        session: session,
                        startsRest: mode == .live && endsRestGroup(entry, next: index + 1 < entries.count ? entries[index + 1] : nil),
                        showsCoach: mode == .live,
                        onPlates: { plateWeight = PlateRequest(weight: $0) },
                        onRecord: { toast in
                            guard mode == .live else { return }
                            withAnimation(.snappy) { recordToast = toast }
                        }
                    )
                }

                Section {
                    Button {
                        showingPicker = true
                    } label: {
                        Label("Übung hinzufügen", systemImage: "plus")
                            .font(.body.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 50)
                            .foregroundStyle(Brand.blue)
                            .background(Brand.blue.opacity(0.14), in: .capsule)
                            .contentShape(.capsule)
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                Section("Notiz") {
                    TextField("Wie lief’s?", text: $session.notes, axis: .vertical)
                        .lineLimit(1...5)
                        .glassRows()
                }
            }
            .listStyle(.insetGrouped)
            .listSectionSpacing(20)
            .glassListBackground()
            .scrollDismissesKeyboard(.interactively)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .safeAreaInset(edge: .bottom) {
                if mode == .live {
                    RestTimerBar()
                }
            }
            .animation(.snappy, value: restTimer.isRunning)
            .overlay(alignment: .top) {
                if let recordToast {
                    RecordToastView(toast: recordToast)
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .task(id: recordToast.id) {
                            try? await Task.sleep(for: .seconds(2.8))
                            withAnimation(.snappy) { self.recordToast = nil }
                        }
                }
            }
            .sensoryFeedback(.impact(weight: .heavy), trigger: recordToast?.id) { _, new in new != nil }
            .sensoryFeedback(.warning, trigger: restTimer.finishedCount)
            .sheet(isPresented: $showingPicker) {
                ExercisePickerView { exercises in
                    WorkoutService.add(exercises, to: session, in: context)
                }
            }
            .sheet(item: $plateWeight) { request in
                PlateCalculatorView(initialWeight: request.weight)
            }
            .confirmationDialog(isEmptyWorkout ? "Leeres Training verwerfen?" : "Training beenden?", isPresented: $showingFinish, titleVisibility: .visible) {
                if !isEmptyWorkout {
                    Button("Beenden") {
                        restTimer.stop()
                        WorkoutService.finish(session, in: context)
                        dismiss()
                    }
                }
                Button(isEmptyWorkout ? "Verwerfen" : "Training verwerfen", role: .destructive) {
                    restTimer.stop()
                    dismiss()
                    WorkoutService.discardAfterDismiss(session, in: context)
                }
                Button("Weiter trainieren", role: .cancel) {}
            } message: {
                let open = WorkoutService.openSetCount(in: session)
                if isEmptyWorkout {
                    Text("Du hast noch keinen Satz abgehakt.")
                } else if open > 0 {
                    Text(open == 1 ? "1 nicht abgehakter Satz wird verworfen." : "\(open) nicht abgehakte Sätze werden verworfen.")
                }
            }
        }
    }

    private var isEmptyWorkout: Bool {
        mode == .live && session.sortedEntries.flatMap(\.sortedSets).allSatisfy { !$0.isCompleted }
    }

    private var setProgress: (done: Int, total: Int) {
        let sets = session.sortedEntries.flatMap(\.sortedSets).filter { $0.kind != .warmup }
        return (sets.filter(\.isCompleted).count, sets.count)
    }

    private var headerSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 14) {
                TextField("Titel", text: $session.title)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.secondary)

                Group {
                    if mode == .live {
                        Text(session.startedAt, style: .timer)
                    } else {
                        Text(DateText.shortDay(session.startedAt))
                    }
                }
                .font(.system(size: 52, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityLabel(mode == .live ? "Dauer" : "Datum")

                let progress = setProgress
                HStack(alignment: .firstTextBaseline, spacing: 20) {
                    HeroStat(label: "Sätze", value: "\(progress.done)", suffix: progress.total > 0 ? "/ \(progress.total)" : nil)
                    HeroStat(label: "Volumen", value: KgFormat.volume(session.totalVolume), suffix: nil)
                    Spacer(minLength: 0)
                }

                SetProgressBar(fraction: progress.total == 0 ? 0 : Double(progress.done) / Double(progress.total))
            }
            .padding(.top, 4)
            .padding(.bottom, 6)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
        }
    }

    private var emptyState: some View {
        Section {
            VStack(spacing: 10) {
                Image(systemName: "dumbbell.fill")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(Brand.gradient)
                    .padding(.bottom, 4)
                Text("Bereit, wenn du es bist")
                    .font(.headline)
                Text("Füge deine erste Übung hinzu und hake jeden Satz ab, sobald er sitzt.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 28)
            .padding(.horizontal, 12)
            .glassRows()
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        switch mode {
        case .live:
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.down")
                }
                .accessibilityLabel("Minimieren")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Beenden") { showingFinish = true }
                    .fontWeight(.semibold)
            }
        case .edit:
            ToolbarItem(placement: .confirmationAction) {
                Button("Fertig") {
                    WorkoutService.removeOpenSets(in: session, context: context)
                    dismiss()
                }
            }
        }
        ToolbarItemGroup(placement: .keyboard) {
            Spacer()
            Button("Fertig") { hideKeyboard() }
        }
    }

    /// Im Supersatz startet die Pause erst nach der letzten Übung der Gruppe.
    private func endsRestGroup(_ entry: ExerciseEntry, next: ExerciseEntry?) -> Bool {
        guard let group = entry.supersetGroup, let next else { return true }
        return next.supersetGroup != group
    }
}

struct RecordToast: Identifiable, Equatable {
    let id = UUID()
    let exercise: String
    let kinds: [RecordKind]
    let set: String
}

/// Kennzahl im Kopf des Trainings: großer Wert, optional mit grauem Zusatz („/ 12“).
private struct HeroStat: View {
    let label: String
    let value: String
    let suffix: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value)
                    .font(.title2.weight(.semibold))
                    .contentTransition(.numericText())
                if let suffix {
                    Text(suffix)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }
            .fontDesign(.rounded)
            .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

/// Fortschritt der Arbeitssätze im Markenverlauf.
private struct SetProgressBar: View {
    let fraction: Double

    var body: some View {
        Capsule()
            .fill(Color.primary.opacity(0.08))
            .frame(height: 6)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule()
                        .fill(LinearGradient(colors: [Brand.blue, Brand.green], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(fraction > 0 ? 6 : 0, proxy.size.width * fraction))
                }
            }
            .animation(.spring(duration: 0.5, bounce: 0.15), value: fraction)
            .accessibilityHidden(true)
    }
}

/// Kurzer Hinweis oben, wenn ein Satz einen Rekord bricht.
private struct RecordToastView: View {
    let toast: RecordToast

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "trophy.fill")
                .font(.title2)
                .foregroundStyle(.yellow)
                .symbolEffect(.bounce, value: toast.id)
            VStack(alignment: .leading, spacing: 1) {
                Text("Neuer Rekord · \(toast.set)")
                    .font(.headline)
                    .monospacedDigit()
                Text("\(toast.exercise) · \(toast.kinds.first?.displayName ?? "")")
                    .font(.subheadline)
                    .foregroundStyle(Color.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.regularMaterial, in: .rect(cornerRadius: 22))
        .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .accessibilityElement(children: .combine)
    }
}

struct PlateRequest: Identifiable {
    let id = UUID()
    let weight: Double
}

/// Eine Übung im Training mit ihren Sätzen.
private struct EntrySection: View {
    @Bindable var entry: ExerciseEntry
    let session: WorkoutSession
    let startsRest: Bool
    let showsCoach: Bool
    let onPlates: (Double) -> Void
    let onRecord: (RecordToast) -> Void
    @Environment(\.modelContext) private var context
    @Environment(RestTimer.self) private var restTimer
    @AppStorage(Prefs.autoRestTimer) private var autoRestTimer = true
    @AppStorage(Prefs.barWeight) private var barWeight = 20.0
    @AppStorage(Prefs.coachEnabled) private var coachEnabled = false

    private var usesBarbell: Bool {
        [.barbell, .ezBar, .smith].contains(entry.exercise?.equipment ?? .other)
    }

    /// Aufwärmsätze werden mit früheren Aufwärmsätzen verglichen, alle anderen mit früheren Arbeitssätzen.
    static func previous(for index: Int, in sets: [SetEntry], from previous: [SetEntry]) -> SetEntry? {
        let isWarmup = sets[index].kind == .warmup
        let position = sets[..<index].filter { ($0.kind == .warmup) == isWarmup }.count
        let candidates = previous.filter { ($0.kind == .warmup) == isWarmup }
        return position < candidates.count ? candidates[position] : nil
    }

    static func summarySets(_ previous: [SetEntry]) -> [SetEntry] {
        let working = previous.filter { $0.kind != .warmup }
        return working.isEmpty ? previous : working
    }

    var body: some View {
        let sets = entry.sortedSets
        let tracking = entry.exercise?.tracking ?? .weightReps
        let previous = entry.exercise.map { WorkoutService.lastCompletedSets(for: $0, excluding: session) } ?? []
        let priorSets = entry.exercise.map { WorkoutService.previousSets(for: $0, excluding: session) } ?? []

        Section {
            SetColumnsHeader(tracking: tracking)
                .glassRows()

            ForEach(Array(sets.enumerated()), id: \.element.id) { index, set in
                SetRowView(
                    set: set,
                    label: label(at: index, in: sets),
                    previous: Self.previous(for: index, in: sets, from: previous),
                    tracking: tracking,
                    isRecord: !AnalyticsService.records(for: set, in: entry, previous: priorSets).isEmpty,
                    onCompleted: { complete(set, tracking: tracking, priorSets: priorSets) }
                )
                .swipeActions(edge: .leading) {
                    Button {
                        withAnimation(.snappy) { WorkoutService.toggleCompleted(set) }
                        if set.isCompleted { complete(set, tracking: tracking, priorSets: priorSets) }
                    } label: {
                        Label(set.isCompleted ? "Offen" : "Erledigt", systemImage: set.isCompleted ? "arrow.uturn.backward" : "checkmark")
                    }
                    .tint(set.isCompleted ? .gray : Brand.green)
                }
                .swipeActions {
                    Button(role: .destructive) {
                        WorkoutService.delete(set, in: context)
                    } label: {
                        Label("Löschen", systemImage: "trash")
                    }
                }
            }

            Button {
                withAnimation(.snappy) { _ = WorkoutService.addSet(to: entry, in: context) }
            } label: {
                Label("Satz hinzufügen", systemImage: "plus")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Brand.blue)
            }
            .glassRows()
        } header: {
            header(previous: previous, tracking: tracking, coach: coachSuggestion)
        }
    }

    private func complete(_ set: SetEntry, tracking: TrackingType, priorSets: [SetSample]) {
        if startsRest && autoRestTimer {
            restTimer.start(seconds: entry.effectiveRestSeconds, exercise: entry.exercise?.name ?? "")
        }
        let kinds = AnalyticsService.records(for: set, in: entry, previous: priorSets)
        if !kinds.isEmpty {
            onRecord(RecordToast(exercise: entry.exercise?.name ?? "", kinds: kinds, set: setText(set, tracking: tracking)))
        }
    }

    /// Nur im laufenden Training, solange noch Arbeitssätze offen sind.
    private var coachSuggestion: CoachSuggestion? {
        guard coachEnabled, showsCoach, !CoachService.openWorkingSets(in: entry).isEmpty else { return nil }
        return CoachService.suggestion(for: entry, in: session)
    }

    private func header(previous: [SetEntry], tracking: TrackingType, coach: CoachSuggestion?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center, spacing: 10) {
                Text(entry.exercise?.name ?? "Unbekannte Übung")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color.primary)
                    .lineLimit(2)
                Spacer(minLength: 8)
                let working = entry.sortedSets.filter { $0.kind != .warmup }
                if !working.isEmpty {
                    let done = working.filter(\.isCompleted).count
                    Text("\(done)/\(working.count)")
                        .font(.caption.weight(.semibold))
                        .fontDesign(.rounded)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .foregroundStyle(done == working.count ? Brand.green : Color.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background((done == working.count ? Brand.green : Color.primary).opacity(0.12), in: .capsule)
                        .animation(.snappy, value: done)
                        .accessibilityLabel("\(done) von \(working.count) Sätzen")
                }
                entryMenu
            }
            if entry.supersetGroup != nil || entry.targetText != nil {
                HStack(spacing: 12) {
                    if let target = entry.targetText {
                        Text(target)
                            .foregroundStyle(Color.secondary)
                    }
                    if entry.supersetGroup != nil {
                        Label("Supersatz", systemImage: "link")
                            .foregroundStyle(.tint)
                    }
                }
                .font(.caption)
            }
            if !previous.isEmpty {
                Text("Letztes Mal: " + Self.summarySets(previous).map { setText($0, tracking: tracking) }.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
                    .lineLimit(2)
            }
            if let coach {
                CoachCard(suggestion: coach, isApplied: CoachService.isApplied(coach, to: entry)) {
                    withAnimation(.snappy) { CoachService.apply(coach, to: entry) }
                }
                .padding(.top, 6)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .textCase(nil)
        .padding(.bottom, 2)
    }

    private var entryMenu: some View {
        Menu {
            Button {
                WorkoutService.move(entry, by: -1)
            } label: {
                Label("Nach oben", systemImage: "arrow.up")
            }
            Button {
                WorkoutService.move(entry, by: 1)
            } label: {
                Label("Nach unten", systemImage: "arrow.down")
            }
            Button {
                WorkoutService.toggleSupersetWithNext(entry)
            } label: {
                Label("Supersatz mit nächster Übung", systemImage: "link")
            }
            if usesBarbell {
                Divider()
                Button {
                    WorkoutService.addWarmups(to: entry, bar: barWeight, in: context)
                } label: {
                    Label("Aufwärmsätze hinzufügen", systemImage: "flame")
                }
                .disabled(!WorkoutService.canAddWarmups(to: entry, bar: barWeight))
                Button {
                    onPlates(entry.sortedSets.filter { $0.kind != .warmup }.map(\.weight).max() ?? barWeight)
                } label: {
                    Label("Scheiben-Rechner", systemImage: "scalemass")
                }
            }
            Divider()
            Button(role: .destructive) {
                WorkoutService.delete(entry, in: context)
            } label: {
                Label("Übung entfernen", systemImage: "trash")
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.body.weight(.semibold))
                .foregroundStyle(Color.secondary)
                .frame(width: 32, height: 32)
                .background(Color.primary.opacity(0.08), in: .circle)
        }
        .accessibilityLabel("Optionen")
    }

    /// Arbeitssätze werden durchnummeriert, andere Satztypen zeigen ihr Kürzel.
    private func label(at index: Int, in sets: [SetEntry]) -> String {
        let set = sets[index]
        guard set.kind == .working else { return set.kind.shortLabel }
        let number = sets[...index].filter { $0.kind != .warmup }.count
        return "\(number)"
    }
}

func setText(_ set: SetEntry, tracking: TrackingType) -> String {
    switch tracking {
    case .duration: "\(set.reps) s"
    case .assistedReps: "−\(KgFormat.string(set.weight)) × \(set.reps)"
    default: KgFormat.set(weight: set.weight, reps: set.reps)
    }
}

private enum SetColumns {
    static let label: CGFloat = 28
    static let weight: CGFloat = 68
    static let reps: CGFloat = 52
    static let check: CGFloat = 32
}

private struct SetColumnsHeader: View {
    let tracking: TrackingType

    var body: some View {
        HStack(spacing: 10) {
            Text("Satz").frame(width: SetColumns.label)
            Text("Vorher").frame(maxWidth: .infinity, alignment: .leading)
            if tracking.hasWeight {
                Text(tracking.weightLabel).frame(width: SetColumns.weight)
            }
            Text(tracking.repsLabel).frame(width: SetColumns.reps)
            Color.clear.frame(width: SetColumns.check, height: 1)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .listRowSeparator(.hidden)
    }
}

private struct SetRowView: View {
    @Bindable var set: SetEntry
    let label: String
    let previous: SetEntry?
    let tracking: TrackingType
    let isRecord: Bool
    let onCompleted: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Menu {
                Picker("Satztyp", selection: $set.kind) {
                    ForEach(SetKind.allCases) { kind in
                        Text(kind.displayName).tag(kind)
                    }
                }
            } label: {
                Text(label)
                    .font(.subheadline.weight(.bold))
                    .fontDesign(.rounded)
                    .monospacedDigit()
                    .foregroundStyle(set.kind == .working ? Color.primary : Color.orange)
                    .frame(width: SetColumns.label, height: SetColumns.label)
                    .background((set.kind == .working ? Color.primary : Color.orange).opacity(0.1), in: .circle)
            }

            Button {
                if let previous {
                    set.weight = previous.weight
                    set.reps = previous.reps
                }
            } label: {
                HStack(spacing: 4) {
                    Text(previous.map { setText($0, tracking: tracking) } ?? "–")
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(Color.secondary)
                    if isRecord {
                        Image(systemName: "trophy.fill")
                            .font(.caption)
                            .foregroundStyle(.yellow)
                            .accessibilityLabel("Rekord")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.borderless)
            .disabled(previous == nil)

            if tracking.hasWeight {
                NumberField(placeholder: "0", value: $set.weight)
                    .inputBackground()
                    .frame(width: SetColumns.weight)
            }

            NumberField(placeholder: "0", value: $set.reps.asDouble, allowsDecimal: false)
                .inputBackground()
                .frame(width: SetColumns.reps)

            Button {
                hideKeyboard()
                withAnimation(.snappy) { WorkoutService.toggleCompleted(set) }
                if set.isCompleted { onCompleted() }
            } label: {
                ZStack {
                    Circle()
                        .strokeBorder(Color.secondary.opacity(0.5), lineWidth: 2)
                        .opacity(set.isCompleted ? 0 : 1)
                    Circle()
                        .fill(Brand.green)
                        .scaleEffect(set.isCompleted ? 1 : 0.4)
                        .opacity(set.isCompleted ? 1 : 0)
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .heavy))
                        .foregroundStyle(.white)
                        .scaleEffect(set.isCompleted ? 1 : 0.4)
                        .opacity(set.isCompleted ? 1 : 0)
                }
                .frame(width: SetColumns.check, height: SetColumns.check)
                .animation(.spring(duration: 0.35, bounce: 0.45), value: set.isCompleted)
            }
            .buttonStyle(.borderless)
            .sensoryFeedback(.success, trigger: set.isCompleted) { _, isDone in isDone }
            .accessibilityLabel(set.isCompleted ? "Satz erledigt" : "Satz abhaken")
        }
        .listRowBackground(
            GlassCardFill()
                .overlay(Brand.green.opacity(set.isCompleted ? 0.1 : 0))
                .animation(.snappy, value: set.isCompleted)
        )
    }
}

private extension View {
    func inputBackground() -> some View {
        font(.body.weight(.semibold))
            .fontDesign(.rounded)
            .padding(.vertical, 8)
            .background(Color.primary.opacity(0.07), in: .rect(cornerRadius: 10, style: .continuous))
    }
}
