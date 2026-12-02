import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import IronmileCore

struct ProfileView: View {
    @Environment(\.modelContext) private var context
    @Query private var sessions: [WorkoutSession]
    @Query private var exercises: [Exercise]

    @State private var exportDocument: ExportDocument?
    @State private var exportType: UTType = .json
    @State private var exportName = ""
    @State private var exporting = false
    @State private var importing = false
    @State private var pendingImport: BackupFile?
    @State private var message: String?
    @AppStorage(Prefs.autoRestTimer) private var autoRestTimer = true
    @AppStorage(Prefs.barWeight) private var barWeight = 20.0
    @AppStorage(Prefs.runVoice) private var runVoice = true
    @AppStorage(Prefs.appearance) private var appearance = Appearance.dark
    @AppStorage(Prefs.coachEnabled) private var coachEnabled = false

    var body: some View {
        NavigationStack {
            List {
                Group {
                    Section {
                        HStack(spacing: 16) {
                            AppMarkTile()
                                .frame(width: 60, height: 60)
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Ironmile")
                                    .font(.title2.weight(.bold))
                                    .fontDesign(.rounded)
                                let finished = sessions.filter(\.isFinished).count
                                Text("\(finished == 1 ? "1 Training" : "\(finished) Trainings") · \(exercises.count) Übungen")
                                    .font(.subheadline)
                                    .foregroundStyle(Color.secondary)
                                    .monospacedDigit()
                            }
                        }
                        .padding(.vertical, 6)
                        .accessibilityElement(children: .combine)
                    }

                    Section {
                        CalorieEntryRow()
                    } header: {
                        Text("Ernährung")
                    }

                    Section("Darstellung") {
                        Picker("Erscheinungsbild", selection: $appearance) {
                            ForEach(Appearance.allCases) { Text($0.title).tag($0) }
                        }
                    }

                    Section {
                        Toggle(isOn: $coachEnabled.animation(.snappy)) {
                            Label {
                                Text("Progression-Coach")
                            } icon: {
                                CoachSymbol(isActive: coachEnabled)
                            }
                        }
                    } footer: {
                        Text("Schlägt im Training Gewicht und Wiederholungen für jede Übung vor: erst mehr Wiederholungen, dann mehr Gewicht. Bei Stillstand empfiehlt er einen Deload.")
                    }

                    Section {
                        Toggle("Pausentimer automatisch", isOn: $autoRestTimer)
                        Picker("Langhantelstange", selection: $barWeight) {
                            ForEach([10.0, 15.0, 20.0], id: \.self) { Text("\(KgFormat.string($0)) kg").tag($0) }
                        }
                        NavigationLink("Hantelscheiben") {
                            PlateSettingsView()
                        }
                    } header: {
                        Text("Training")
                    } footer: {
                        Text("Der Timer startet nach jedem abgehakten Satz mit der Pause der Übung bzw. aus dem Plan.")
                    }

                    Section {
                        Toggle("Ansage pro Kilometer", isOn: $runVoice)
                    } header: {
                        Text("Laufen")
                    } footer: {
                        Text("Zeit, Durchschnittspace und letzter Kilometer werden angesagt. Musik wird dabei kurz leiser.")
                    }

                    Section {
                        Button {
                            export(csv: false)
                        } label: {
                            Label("Backup exportieren", systemImage: "square.and.arrow.up")
                        }
                        Button {
                            export(csv: true)
                        } label: {
                            Label("Als Tabelle exportieren (CSV)", systemImage: "tablecells")
                        }
                        Button {
                            importing = true
                        } label: {
                            Label("Backup importieren", systemImage: "square.and.arrow.down")
                        }
                    } header: {
                        Text("Daten")
                    } footer: {
                        Text("Deine Daten liegen nur auf diesem iPhone. Sichere regelmäßig ein Backup in der Dateien-App oder in iCloud Drive.")
                    }

                    Section {
                        LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "–")
                    }
                }
                .glassRows()
            }
            .glassListBackground()
            .navigationTitle("Profil")
            .fileExporter(
                isPresented: $exporting,
                document: exportDocument,
                contentType: exportType,
                defaultFilename: exportName
            ) { result in
                if case .failure(let error) = result {
                    message = error.localizedDescription
                }
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                loadImport(result)
            }
            .confirmationDialog(
                "Backup importieren",
                isPresented: Binding(get: { pendingImport != nil }, set: { if !$0 { pendingImport = nil } }),
                titleVisibility: .visible,
                presenting: pendingImport
            ) { file in
                Button("Zusammenführen") { restore(file, replacing: false) }
                Button("Alles ersetzen", role: .destructive) { restore(file, replacing: true) }
                Button("Abbrechen", role: .cancel) {}
            } message: { file in
                Text("\(file.workouts.count) Trainings vom \(DateText.shortDay(file.exportedAt)). „Zusammenführen“ übernimmt nur Fehlendes, „Alles ersetzen“ löscht vorher alle Daten auf diesem iPhone.")
            }
            .alert("Backup", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK") {}
            } message: {
                Text(message ?? "")
            }
        }
    }

    private func export(csv: Bool) {
        do {
            let file = try BackupService.makeBackup(from: context)
            let stamp = Date().formatted(.iso8601.year().month().day())
            if csv {
                exportDocument = ExportDocument(data: Data(BackupCodec.csv(file).utf8))
                exportType = .commaSeparatedText
                exportName = "Ironmile-\(stamp).csv"
            } else {
                exportDocument = ExportDocument(data: try BackupCodec.encode(file))
                exportType = .json
                exportName = "Ironmile-Backup-\(stamp).json"
            }
            exporting = true
        } catch {
            message = error.localizedDescription
        }
    }

    private func loadImport(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let accessing = url.startAccessingSecurityScopedResource()
            defer { if accessing { url.stopAccessingSecurityScopedResource() } }
            pendingImport = try BackupCodec.decode(Data(contentsOf: url))
        } catch {
            message = "Die Datei konnte nicht gelesen werden. \(error.localizedDescription)"
        }
    }

    private func restore(_ file: BackupFile, replacing: Bool) {
        do {
            let summary = try BackupService.restore(file, into: context, replacing: replacing)
            if replacing {
                ExerciseSeeder.seedIfNeeded(context: context)
            }
            message = summary.text
        } catch {
            message = error.localizedDescription
        }
    }
}

/// Welche Scheiben gibt es im eigenen Gym? Grundlage für den Scheiben-Rechner.
struct PlateSettingsView: View {
    @AppStorage(Prefs.availablePlates) private var platesText = Prefs.defaultPlates

    private static let options: [Double] = [25, 20, 15, 10, 5, 2.5, 2, 1.25, 1, 0.5]

    var body: some View {
        let selected = Set(Prefs.plates(from: platesText))
        List {
            Section {
                ForEach(Self.options, id: \.self) { plate in
                    Toggle("\(KgFormat.string(plate)) kg", isOn: Binding(
                        get: { selected.contains(plate) },
                        set: { isOn in
                            var next = selected
                            if isOn { next.insert(plate) } else { next.remove(plate) }
                            platesText = Prefs.text(from: Array(next))
                        }
                    ))
                }
            } footer: {
                Text("Der Scheiben-Rechner nutzt nur die hier eingeschalteten Scheiben.")
            }
        }
        .navigationTitle("Hantelscheiben")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json, .commaSeparatedText] }

    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
