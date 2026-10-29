//
//  StrongImportView.swift
//
//  Ablauf des Strong-Imports in drei Schritten: Anleitung, Datei wählen und Vorschau prüfen,
//  importieren. Die eigentliche Logik (Datei lesen, Übungen zuordnen, speichern) steckt in `StrongImport`.
//  Hat der Import Abzeichen freigeschaltet, folgt der Schmiede-Moment (`BadgeForgeView`, 29.10.2026).
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// Strong-Export auswählen, Vorschau prüfen, importieren. Alles bleibt auf dem iPhone.
struct StrongImportView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(filter: #Predicate<Workout> { $0.isDemo }) private var demoWorkouts: [Workout]

    @State private var showPicker = false
    @State private var preview: StrongImport.Preview?
    @State private var duplicates = 0
    @State private var fileName = ""
    @State private var unit: StrongImport.WeightUnit = .kg
    @State private var removeDemo = true
    @State private var errorText: String?
    @State private var isImporting = false
    @State private var result: StrongImport.Result?
    @AppStorage("weeklyGoal") private var weeklyGoal = 3
    /// Abzeichen, die der Import neu freigeschaltet hat (Joshi, 29.10.2026: Wechsler belohnen).
    @State private var forgedBadges: [AwardBadge] = []
    @State private var showForge = false

    var body: some View {
        ZStack {
            GlowBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let result {
                        resultCard(result)
                    } else if let preview {
                        previewCard(preview)
                        optionsCard
                    } else {
                        stepsCard
                    }

                    if let errorText {
                        Label(errorText, systemImage: "exclamationmark.triangle.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Theme.goldInk)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.goldSoft))
                    }

                    Label(L("Die Datei wird nur auf deinem iPhone gelesen und nirgendwohin geschickt.",
                            "The file is only read on your iPhone and never sent anywhere."),
                          systemImage: "lock.fill")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.muted)
                }
                .padding(16)
            }
        }
        .safeAreaInset(edge: .bottom) {
            bottomButton
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
        }
        .navigationTitle(L("Aus Strong importieren", "Import from Strong"))
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $showPicker, allowedContentTypes: [.commaSeparatedText, .plainText, .text]) { picked in
            load(picked)
        }
        // Eigenes Einblenden statt des Hochschiebens von unten, deshalb ohne System-Animation und mit klarem Hintergrund.
        .fullScreenCover(isPresented: $showForge) {
            BadgeForgeView(badges: forgedBadges) {
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { showForge = false }
            }
            .presentationBackground(.clear)
        }
    }

    // MARK: Inhalte

    private var stepsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("So holst du deine Trainings aus Strong", "How to get your workouts out of Strong"))
                .font(.system(size: 17, weight: .heavy))
                .foregroundStyle(Theme.fg)
            step(1, L("In Strong: Profil, dann Zahnrad (Einstellungen).", "In Strong: Profile, then the gear (Settings)."))
            step(2, L("„Workouts exportieren“ antippen und die Datei in „Dateien“ sichern.", "Tap “Export Workouts” and save the file to Files."))
            step(3, L("Hier „Datei auswählen“ und die gespeicherte CSV-Datei öffnen.", "Tap “Choose file” here and open the saved CSV file."))
            Text(L("Aufwärmsätze werden übersprungen. Vorlagen und Körpermaße exportiert Strong nicht mit.",
                   "Warm-up sets are skipped. Strong doesn't export routines or body measurements."))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .glassCard(padding: 16)
    }

    private func step(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(number)")
                .font(AppFont.number(18))
                .foregroundStyle(Theme.ember)
                .frame(width: 18)
            Text(text)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.fg)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func previewCard(_ preview: StrongImport.Preview) -> some View {
        let newCount = preview.workouts.count - duplicates
        return VStack(alignment: .leading, spacing: 12) {
            Text(fileName)
                .font(AppFont.label)
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(Fmt.int(newCount))
                    .font(AppFont.number(48))
                    .foregroundStyle(Theme.fg)
                Text(newCount == 1 ? L("Training zum Importieren", "workout to import") : L("Trainings zum Importieren", "workouts to import"))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            if let first = preview.firstDate, let last = preview.lastDate {
                infoRow(L("Zeitraum", "Period"), Fmt.shortDay(first) + " – " + Fmt.shortDay(last))
            }
            infoRow(L("Sätze", "Sets"), Fmt.int(preview.setCount))
            infoRow(L("Übungen", "Exercises"), Fmt.int(preview.exerciseNames.count))
            if duplicates > 0 {
                infoRow(L("Schon vorhanden", "Already there"), L("\(duplicates) Trainings, werden übersprungen", "\(duplicates) workouts, skipped"))
            }
            if preview.warmupsSkipped > 0 {
                infoRow(L("Aufwärmsätze", "Warm-up sets"), L("\(preview.warmupsSkipped) übersprungen", "\(preview.warmupsSkipped) skipped"))
            }
            if preview.durationsEstimated > 0 {
                infoRow(L("Dauer geschätzt", "Duration estimated"), L("\(preview.durationsEstimated) Trainings ohne plausible Dauer", "\(preview.durationsEstimated) workouts without a plausible duration"))
            }
            Button(L("Andere Datei wählen", "Choose another file")) { showPicker = true }
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Theme.ember)
                .padding(.top, 2)
        }
        .glassCard(padding: 16)
    }

    private func infoRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .foregroundStyle(Theme.muted)
            Spacer(minLength: 12)
            Text(value)
                .foregroundStyle(Theme.fg)
                .multilineTextAlignment(.trailing)
        }
        .font(.system(size: 14, weight: .semibold))
    }

    private var optionsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("In welcher Einheit hast du in Strong getrackt?", "Which unit did you track in Strong?"))
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Theme.fg)
            Picker(L("Einheit", "Unit"), selection: $unit) {
                Text("kg").tag(StrongImport.WeightUnit.kg)
                Text("lbs").tag(StrongImport.WeightUnit.lbs)
            }
            .pickerStyle(.segmented)
            Text(L("Die Datei enthält nur Zahlen ohne Einheit. Bei lbs rechnet die App in kg um.",
                   "The file only contains numbers without a unit. For lbs, the app converts to kg."))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)

            if !demoWorkouts.isEmpty {
                Divider()
                Toggle(isOn: $removeDemo) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("Beispieldaten entfernen", "Remove sample data"))
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(Theme.fg)
                        Text(L("Sonst mischen sich Beispiel-Trainings mit deinen echten.", "Otherwise sample workouts mix with your real ones."))
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Theme.muted)
                    }
                }
                .tint(Theme.ember)
            }
        }
        .glassCard(padding: 16)
    }

    private func resultCard(_ result: StrongImport.Result) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(Theme.good)
            Text(result.imported == 1 ? L("1 Training importiert", "1 workout imported") : L("\(Fmt.int(result.imported)) Trainings importiert", "\(Fmt.int(result.imported)) workouts imported"))
                .font(AppFont.title(24))
                .foregroundStyle(Theme.fg)
            if result.newExercises > 0 {
                Text(L("\(result.newExercises) Übungen aus Strong wurden als eigene Übungen angelegt. Die Muskelgruppe ist aus dem Namen geschätzt.",
                       "\(result.newExercises) exercises from Strong were added as custom exercises. The muscle group is estimated from the name."))
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if result.duplicates > 0 {
                Text(L("\(result.duplicates) Trainings waren schon vorhanden und wurden übersprungen.",
                       "\(result.duplicates) workouts were already there and were skipped."))
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.muted)
            }
            Text(L("Level, Streak und Rekorde sind jetzt aus deinem ganzen Verlauf berechnet.",
                   "Level, streak and records are now calculated from your full history."))
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: 16)
    }

    @ViewBuilder
    private var bottomButton: some View {
        if result != nil {
            Button(L("Fertig", "Done")) { dismiss() }
                .buttonStyle(ChunkyButtonStyle())
        } else if let preview {
            let count = preview.workouts.count - duplicates
            Button {
                runImport(preview)
            } label: {
                HStack(spacing: 10) {
                    if isImporting {
                        ProgressView().tint(.white)
                        Text(L("Wird importiert …", "Importing …"))
                    } else {
                        Text(count == 1 ? L("1 Training importieren", "Import 1 workout") : L("\(Fmt.int(count)) Trainings importieren", "Import \(Fmt.int(count)) workouts"))
                    }
                }
            }
            .buttonStyle(ChunkyButtonStyle())
            .disabled(isImporting || count == 0)
            .accessibilityLabel(isImporting ? L("Import läuft", "Import running") : L("\(count) Trainings importieren", "Import \(count) workouts"))
        } else {
            Button(L("Datei auswählen", "Choose file")) { showPicker = true }
                .buttonStyle(ChunkyButtonStyle())
        }
    }

    // MARK: Ablauf

    private func load(_ picked: Result<URL, Error>) {
        errorText = nil
        guard case .success(let url) = picked else {
            errorText = L("Die Datei konnte nicht geöffnet werden.", "The file couldn't be opened.")
            return
        }
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        // Höchstens `maxFileBytes` + 1 Byte lesen. So wird eine riesige Datei gar nicht erst
        // komplett in den Speicher geladen, und das eine Byte mehr zeigt, dass sie zu groß ist.
        let limit = StrongImport.maxFileBytes
        let read: Data? = {
            guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
            defer { try? handle.close() }
            return try? handle.read(upToCount: limit + 1)
        }()
        if let read, read.count > limit {
            errorText = L("Die Datei ist größer als \(limit / 1024 / 1024) MB. Ein Strong-Export ist normalerweise viel kleiner.",
                          "The file is larger than \(limit / 1024 / 1024) MB. A Strong export is usually much smaller.")
            return
        }
        guard let data = read else {
            errorText = L("Die Datei konnte nicht gelesen werden. Speicher sie in „Dateien“ und versuch es noch einmal.",
                          "The file couldn't be read. Save it to Files and try again.")
            return
        }
        do {
            let parsed = try StrongImport.parse(String(decoding: data, as: UTF8.self))
            preview = parsed
            fileName = url.lastPathComponent
            duplicates = StrongImport.duplicateCount(parsed, context: context)
        } catch {
            preview = nil
            errorText = L("Das sieht nicht nach einem Strong-Export aus. Erwartet wird die CSV-Datei aus „Workouts exportieren“ in Strong.",
                          "This doesn't look like a Strong export. Expected is the CSV file from “Export Workouts” in Strong.")
        }
    }

    /// Engine über alle abgeschlossenen Trainings, wie sie Dashboard und Erfolge sehen.
    private func currentEngine() -> ProgressEngine {
        let finished = (try? context.fetch(FetchDescriptor<Workout>(predicate: #Predicate<Workout> { $0.finishedAt != nil }))) ?? []
        return ProgressCache.shared.engine(workouts: finished, weeklyGoal: weeklyGoal)
    }

    private func runImport(_ preview: StrongImport.Preview) {
        isImporting = true
        Task { @MainActor in
            // Kurz Zeit lassen, damit die Ladeanzeige erscheint. Hunderte Trainings brauchen ein paar Sekunden.
            try? await Task.sleep(nanoseconds: 50_000_000)
            // Welche Abzeichen gab es vorher? Die Engine für den alten Stand liegt meist schon im Zwischenspeicher.
            let before = BadgeCatalog.trainingUnlockedIDs(engine: currentEngine())
            result = StrongImport.run(preview, unit: unit, removeDemo: removeDemo && !demoWorkouts.isEmpty, context: context)
            // Der Import kann alte Trainings nachträglich als „Strong“ markieren und setzt Rekorde neu.
            // Die zwischengespeicherten Kopien wissen davon nichts, deshalb einmal alles neu lesen.
            ProgressCache.shared.invalidate()
            // Neu rechnen kostet bei vielen Trainings ein paar hundert Millisekunden, das Dashboard nutzt
            // die Engine danach aus dem Zwischenspeicher weiter.
            forgedBadges = BadgeCatalog.badges(engine: currentEngine())
                .filter { $0.unlocked && $0.id != BadgeCatalog.introBadgeID && !before.contains($0.id) }
            // Hier schon geschmiedet, also in „Erfolge“ nicht noch einmal.
            BadgeSeen.markSeen(forgedBadges.map(\.id))
            isImporting = false
            if forgedBadges.isEmpty {
                Haptics.success()
            } else {
                // Der Schmiede-Moment vibriert selbst. Ohne System-Animation, er blendet sich selbst ein.
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { showForge = true }
            }
        }
    }
}
