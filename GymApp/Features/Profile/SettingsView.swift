//
//  SettingsView.swift
//
//  Einstellungen als Übersicht mit Unterseiten (03.11.2026): Profil, Training, Crew & Privatsphäre,
//  Darstellung, Daten, Hilfe & Info, in Debug-Builds Entwicklung. Ganz unten steht der Code-Stand aus `BuildInfo`.
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// Einstellungen: Erscheinungsbild, Sprache, Training, Daten.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    @AppStorage(AppLanguage.storageKey) private var language = AppLanguage.system.rawValue
    @AppStorage(AppAppearance.storageKey) private var appearance = AppAppearance.defaultValue.rawValue
    @AppStorage(AppPalette.storageKey) private var palette = AppPalette.ember.rawValue
    @State private var paywallFeature: ProFeature?
    @AppStorage("weeklyGoal") private var weeklyGoal = 3
    @AppStorage("restSeconds") private var restSeconds = 90
    @AppStorage(WeightStep.fineStepsKey) private var fineSteps = false
    @AppStorage(UserProfile.nameKey) private var userName = ""
    @AppStorage(TogetherService.nameKey) private var togetherName = ""
    @AppStorage(TogetherService.showWeightsKey) private var togetherShowWeights = false
    @AppStorage(CrewService.liveKey) private var crewShareLive = false
    @AppStorage(CrewProgress.shareWorkoutKey) private var crewShareWorkout = true
    @AppStorage(CrewProgress.shareRecordKey) private var crewShareRecords = true

    @Query(filter: #Predicate<Workout> { $0.isDemo }) private var demoWorkouts: [Workout]
    @State private var confirmDeleteDemo = false
    @Query(filter: #Predicate<Workout> { $0.importSource != nil }) private var importedWorkouts: [Workout]
    @State private var confirmRemoveImport = false
    @State private var removedImportCount: Int?
    @State private var exportDocument: CSVDocument?
    @State private var showExporter = false
    /// Nur in Xcode-Builds: Paywall ansehen, auch wenn Pro noch ausgeschaltet ist.
    @State private var showPaywallPreview = false
    @State private var exportMessage: String?
    @State private var showIntro = false

    /// Nur Trainings aus Strong. Wiederhergestellte eigene Sicherungen (`backup`) gehören nicht dazu.
    private var strongWorkouts: [Workout] {
        importedWorkouts.filter { $0.importSource == StrongImport.sourceTag }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                GlowBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        hubRow(L("Profil", "Profile"), L("Dein Name", "Your name"), "person.crop.circle.fill") {
                            page(L("Profil", "Profile")) { profilePage }
                        }
                        hubRow(L("Training", "Training"), L("Wochenziel, Pause, Gewichtsschritte, Umleitung", "Weekly goal, rest, weight steps, redirect"), "dumbbell.fill") {
                            page(L("Training", "Training")) { trainingPage }
                        }
                        hubRow(L("Crew & Privatsphäre", "Crew & privacy"), L("Was andere von dir sehen", "What others see of you"), "person.2.fill") {
                            page(L("Crew & Privatsphäre", "Crew & privacy")) { crewPage }
                        }
                        hubRow(L("Darstellung", "Appearance"), L("Hell/Dunkel, Farbe, Sprache", "Light/dark, color, language"), "paintbrush.fill") {
                            page(L("Darstellung", "Appearance")) { appearancePage }
                        }
                        hubRow(L("Daten", "Data"), L("Strong-Import, CSV-Export, Beispieldaten", "Strong import, CSV export, sample data"), "externaldrive.fill") {
                            page(L("Daten", "Data")) { dataPage }
                        }
                        hubRow(L("Hilfe & Info", "Help & info"), L("Einführung, Version", "Introduction, version"), "questionmark.circle.fill") {
                            page(L("Hilfe & Info", "Help & info")) { helpPage }
                        }
                        #if DEBUG
                        hubRow(L("Entwicklung", "Development"), L("Testszenarien, Paywall", "Test scenarios, paywall"), "flask.fill") {
                            page(L("Entwicklung", "Development")) { developmentPage }
                        }
                        #endif

                        // Code-Stand: zeigt nach dem Neustart, ob das Update wirklich angekommen ist.
                        VStack(spacing: 3) {
                            Text("\(BuildInfo.appName) \(BuildInfo.appVersion) (\(BuildInfo.buildNumber))")
                            Text(L("Code-Stand \(BuildInfo.stamp)", "Code version \(BuildInfo.stamp)"))
                            if let built = BuildInfo.builtAt {
                                Text(L("Gebaut \(built.formatted(date: .numeric, time: .shortened))",
                                       "Built \(built.formatted(date: .numeric, time: .shortened))"))
                            }
                        }
                        .font(AppFont.label)
                        .foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.center)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 16)
                    }
                    .padding(16)
                }
            }
            .navigationTitle(L("Einstellungen", "Settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Fertig", "Done")) { dismiss() }
                        .fontWeight(.heavy)
                }
            }
        }
        .proPaywall($paywallFeature)
    }

    // MARK: Unterseiten (Joshi, 03.11.2026: Einstellungen ordentlich strukturieren)

    @ViewBuilder private var profilePage: some View {
        SectionTitle(title: L("Dein Name", "Your name"))
        TextField(L("Für die Begrüßung (freiwillig)", "For the greeting (optional)"), text: $userName)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(Theme.fg)
            .textContentType(.givenName)
            .textInputAutocapitalization(.words)
            .autocorrectionDisabled()
            .submitLabel(.done)
            .frame(minHeight: 44)
            .onChange(of: userName) { _, new in
                let limited = UserProfile.limited(new)
                if limited != new { userName = limited }
            }
            .padding(.horizontal, 6)
            .glassCard(padding: 8)
    }

    @ViewBuilder private var trainingPage: some View {
        VStack(spacing: 0) {
            Stepper(value: $weeklyGoal, in: 1...7) {
                settingLabel(
                    L("Wochenziel", "Weekly goal"),
                    value: weeklyGoal == 1 ? L("1 Training pro Woche", "1 workout per week") : L("\(weeklyGoal) Trainings pro Woche", "\(weeklyGoal) workouts per week")
                )
            }
            .padding(.vertical, 8)
            Divider()
            Stepper(value: $restSeconds, in: 30...300, step: 15) {
                settingLabel(L("Standard-Pause", "Default rest"), value: Fmt.duration(Double(restSeconds)) + " min")
            }
            .padding(.vertical, 8)
            Divider()
            Toggle(isOn: $fineSteps) {
                settingLabel(
                    L("Feine Gewichtsschritte", "Fine weight steps"),
                    value: fineSteps
                        ? L("Immer 1,25 kg pro Tipp", "Always 1.25 kg per tap")
                        : L("Je nach Gerät: Langhantel 2,5 · Kurzhantel 2 · Maschine 5 kg", "By equipment: barbell 2.5 · dumbbell 2 · machine 5 kg")
                )
            }
            .tint(Theme.ember)
            .padding(.vertical, 8)
        }
        .glassCard(padding: 14)
        // Ablenkende Apps im Training umleiten (Joshi, 29.10.2026). Den Fokus per Kurzbefehl
        // gab es hier kurz, er ist wieder raus: Einen Fokus kann jeder selbst einschalten.
        NavigationLink {
            RedirectSetupView()
        } label: {
            HStack {
                Label(L("Instagram & Co. umleiten", "Redirect Instagram & co."), systemImage: "arrow.uturn.backward")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.fg)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .glassCard(padding: 16)
    }

    @ViewBuilder private var crewPage: some View {
        SectionTitle(title: L("Zusammen trainieren", "Train together"))
        VStack(spacing: 0) {
            TextField(L("Name für Train Together", "Name for Train Together"), text: $togetherName)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.fg)
                .textInputAutocapitalization(.words)
                .submitLabel(.done)
                .frame(minHeight: 44)
                .onChange(of: togetherName) { _, new in
                    if new.count > TogetherService.maxNameLength {
                        togetherName = String(new.prefix(TogetherService.maxNameLength))
                    }
                    TogetherService.shared.settingsChanged()
                }
            Divider()
            Toggle(isOn: $togetherShowWeights) {
                settingLabel(L("Gewichte zeigen", "Show weights"),
                             value: L("Dein letzter Satz, z. B. 80 kg × 8", "Your last set, e.g. 80 kg × 8"))
            }
            .tint(Theme.ember)
            .padding(.vertical, 8)
            .onChange(of: togetherShowWeights) {
                TogetherService.shared.settingsChanged()
            }
        }
        .glassCard(padding: 14)

        SectionTitle(title: L("Crew", "Crew"))
            .padding(.top, 8)
        VStack(spacing: 0) {
            Toggle(isOn: $crewShareWorkout) {
                settingLabel(L("Trainingswerte teilen", "Share workout details"),
                             value: L("Name, Dauer und Sätze deiner Trainings im Feed", "Name, duration and sets of your workouts in the feed"))
            }
            .tint(Theme.ember)
            .padding(.vertical, 8)
            Divider()
            Toggle(isOn: $crewShareRecords) {
                settingLabel(L("Rekorde mit Gewicht teilen", "Share records with weight"),
                             value: L("Übung, Gewicht und Wiederholungen, sonst nur „Neuer Rekord“", "Exercise, weight and reps, otherwise just “New record”"))
            }
            .tint(Theme.ember)
            .padding(.vertical, 8)
        }
        .glassCard(padding: 14)
        .onChange(of: crewShareWorkout) {
            Task { await CrewService.shared.sharingChanged() }
        }
        .onChange(of: crewShareRecords) {
            Task { await CrewService.shared.sharingChanged() }
        }

        Toggle(isOn: $crewShareLive) {
            settingLabel(L("Zeigen, wenn ich trainiere", "Show when I'm training"),
                         value: L("Deine Crew sieht „gerade im Training“ und kann dich einladen. Nur solange das Training läuft.",
                                  "Your crew sees “training now” and can invite you. Only while the workout runs."))
        }
        .tint(Theme.ember)
        .glassCard(padding: 14)
        .onChange(of: crewShareLive) {
            Task { await CrewService.shared.publishLiveStatus() }
        }

        Text(L("Deine Trainings bleiben auf deinem iPhone. Die Crew sieht Wochenziel, Serie, deine Einträge im Feed und was du hier freigibst.",
               "Your workouts stay on your iPhone. Your crew sees weekly goal, streak, your feed entries and what you allow here."))
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Theme.muted)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 4)
    }

    @ViewBuilder private var appearancePage: some View {
        SectionTitle(title: L("Erscheinungsbild", "Appearance"))
            .padding(.top, 8)
        HStack(spacing: 8) {
            ForEach(AppAppearance.allCases) { option in
                appearanceTile(option)
            }
        }

        SectionTitle(title: L("Farbe", "Color"))
            .padding(.top, 8)
        HStack(spacing: 8) {
            ForEach(AppPalette.allCases) { option in
                paletteTile(option)
            }
        }

        SectionTitle(title: L("Sprache", "Language"))
            .padding(.top, 8)
        VStack(spacing: 0) {
            ForEach(AppLanguage.allCases) { option in
                languageRow(option)
                if option != AppLanguage.allCases.last {
                    Divider()
                }
            }
        }
        .glassCard(padding: 6)
    }

    @ViewBuilder private var dataPage: some View {
        NavigationLink {
            StrongImportView()
        } label: {
            HStack {
                Label(L("Aus Strong importieren", "Import from Strong"), systemImage: "square.and.arrow.down")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.fg)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
        .glassCard(padding: 16)

        // CSV-Export (S6): Sicherung oder Wechsel. Die Datei lässt sich über
        // „Aus Strong importieren“ wieder einlesen.
        Button {
            exportCSV()
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Label(L("Trainings exportieren (CSV)", "Export workouts (CSV)"), systemImage: "square.and.arrow.up")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.fg)
                Text(L("Als Sicherung in „Dateien“ speichern. Lässt sich über „Aus Strong importieren“ wieder einlesen.",
                       "Save a backup to Files. You can read it back in with “Import from Strong”."))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                    .padding(.leading, 30)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
        .glassCard(padding: 16)
        .fileExporter(isPresented: $showExporter, document: exportDocument, contentType: .commaSeparatedText,
                      defaultFilename: CSVExport.fileName()) { result in
            switch result {
            case .success:
                exportMessage = L("Export gespeichert.", "Export saved.")
                Haptics.success()
            case .failure:
                exportMessage = L("Export konnte nicht gespeichert werden.", "Export couldn't be saved.")
            }
        }

        if let exportMessage {
            Label(exportMessage, systemImage: "info.circle.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.muted)
        }

        if !strongWorkouts.isEmpty {
            Button(role: .destructive) {
                confirmRemoveImport = true
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Label(L("Strong-Import entfernen", "Remove Strong import"), systemImage: "arrow.uturn.backward")
                        .font(.system(size: 15, weight: .bold))
                    Text(strongWorkouts.count == 1
                         ? L("1 Training aus Strong", "1 workout from Strong")
                         : L("\(Fmt.int(strongWorkouts.count)) Trainings aus Strong", "\(Fmt.int(strongWorkouts.count)) workouts from Strong"))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .padding(.leading, 30)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .glassCard(padding: 16)
            .confirmationDialog(L("Strong-Import entfernen?", "Remove Strong import?"), isPresented: $confirmRemoveImport, titleVisibility: .visible) {
                Button(L("\(strongWorkouts.count) Trainings löschen", "Delete \(strongWorkouts.count) workouts"), role: .destructive) {
                    removedImportCount = StrongImport.removeImported(context: context)
                    Haptics.success()
                }
                Button(L("Abbrechen", "Cancel"), role: .cancel) {}
            } message: {
                Text(L("Alle Trainings aus Strong werden gelöscht. Trainings, die du in der App erfasst hast, bleiben. Du kannst die Datei danach jederzeit neu importieren.",
                       "All workouts from Strong will be deleted. Workouts you logged in the app stay. You can import the file again any time."))
            }
        }

        if let removedImportCount {
            Label(removedImportCount == 1
                  ? L("1 Training aus Strong entfernt.", "1 workout from Strong removed.")
                  : L("\(Fmt.int(removedImportCount)) Trainings aus Strong entfernt.", "\(Fmt.int(removedImportCount)) workouts from Strong removed."),
                  systemImage: "checkmark.circle.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.muted)
        }

        if !demoWorkouts.isEmpty {
            Button(role: .destructive) {
                confirmDeleteDemo = true
            } label: {
                Label(L("Beispieldaten löschen", "Delete sample data"), systemImage: "trash")
                    .font(.system(size: 15, weight: .bold))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .glassCard(padding: 16)
            .confirmationDialog(L("Beispieldaten löschen?", "Delete sample data?"), isPresented: $confirmDeleteDemo, titleVisibility: .visible) {
                Button(L("Löschen", "Delete"), role: .destructive) { deleteDemo() }
                Button(L("Abbrechen", "Cancel"), role: .cancel) {}
            } message: {
                Text(L("Die mitgelieferten Beispiel-Trainings werden entfernt. Deine eigenen Trainings bleiben erhalten.",
                       "The included sample workouts will be removed. Your own workouts stay."))
            }
        }
    }

    @ViewBuilder private var helpPage: some View {
        Button {
            showIntro = true
        } label: {
            HStack {
                Label(L("Einführung ansehen", "View introduction"), systemImage: "sparkles")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.fg)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .glassCard(padding: 16)
        .fullScreenCover(isPresented: $showIntro) {
            OnboardingView {
                showIntro = false
            }
        }
    }

    #if DEBUG
    @ViewBuilder private var developmentPage: some View {
        NavigationLink {
            TestScenariosView()
        } label: {
            HStack {
                Label(L("Testszenarien", "Test scenarios"), systemImage: "flask.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.fg)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
        .glassCard(padding: 16)
        Button {
            showPaywallPreview = true
        } label: {
            HStack {
                Label(L("Pro-Paywall ansehen", "Preview Pro paywall"), systemImage: "star.circle.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.fg)
                Spacer()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
        .glassCard(padding: 16)
        .sheet(isPresented: $showPaywallPreview) {
            ProPaywallView(feature: .splitSides)
        }
        Text(L("Nur in Builds aus Xcode sichtbar.", "Only visible in builds from Xcode."))
            .font(AppFont.label)
            .foregroundStyle(Theme.muted)
    }
    #endif

    /// Eine Unterseite im Stil der Einstellungen.
    private func page<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        ZStack {
            GlowBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    content()
                }
                .padding(16)
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func hubRow<Destination: View>(_ title: String, _ detail: String, _ symbol: String,
                                           @ViewBuilder destination: @escaping () -> Destination) -> some View {
        NavigationLink {
            destination()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.ember)
                    .frame(width: 40, height: 40)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.emberSoft))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundStyle(Theme.fg)
                    Text(detail)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(2)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.muted)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .glassCard(padding: 14)
    }

    // MARK: Bausteine

    /// Palette wählen. Ember ist immer frei, die anderen sind Pro-Kandidaten (`ProFeature.themes`).
    private func paletteTile(_ option: AppPalette) -> some View {
        let selected = palette == option.rawValue
        return Button {
            Haptics.tap()
            if option == .ember || ProStore.shared.isUnlocked(.themes) {
                AppPalette.current = option
            } else {
                paywallFeature = .themes
            }
        } label: {
            VStack(spacing: 6) {
                HStack(spacing: -6) {
                    Circle().fill(Color(uiColor: UIColor(hex: option.dark.accent)))
                    Circle().fill(Color(uiColor: UIColor(hex: option.dark.data)))
                }
                .frame(width: 44, height: 24)
                Text(option.title)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Theme.fg)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.track))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(selected ? Theme.fg : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(option.title)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private func appearanceTile(_ option: AppAppearance) -> some View {
        let selected = appearance == option.rawValue
        return Button {
            Haptics.tap()
            appearance = option.rawValue
        } label: {
            VStack(spacing: 8) {
                Image(systemName: option.symbol)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(selected ? Theme.ember : Theme.muted)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(selected ? Theme.emberSoft : Theme.track))
                Text(option.title)
                    .font(.system(size: 14, weight: .heavy))
                    .foregroundStyle(Theme.fg)
            }
            .frame(maxWidth: .infinity)
            .glassCard(radius: 20, padding: 14)
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Theme.ember, lineWidth: 2)
                    .opacity(selected ? 1 : 0)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private func languageRow(_ option: AppLanguage) -> some View {
        let selected = language == option.rawValue
        return Button {
            Haptics.tap()
            language = option.rawValue
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(option.title)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Theme.fg)
                    if option == .system {
                        Text(L("Folgt der iPhone-Sprache", "Follows your iPhone language"))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                    }
                }
                Spacer()
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundStyle(Theme.ember)
                }
            }
            .padding(.horizontal, 10)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private func settingLabel(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Theme.fg)
            Text(value)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.muted)
        }
    }

    /// Liest alle abgeschlossenen Trainings und öffnet danach den Speichern-Dialog.
    private func exportCSV() {
        exportMessage = nil
        let finished = (try? context.fetch(FetchDescriptor<Workout>(predicate: #Predicate<Workout> { $0.finishedAt != nil }))) ?? []
        guard !finished.isEmpty else {
            exportMessage = L("Noch keine abgeschlossenen Trainings zum Exportieren.", "No finished workouts to export yet.")
            return
        }
        let exercises = (try? context.fetch(FetchDescriptor<Exercise>())) ?? []
        exportDocument = CSVDocument(text: CSVExport.make(workouts: finished, exercises: exercises))
        showExporter = true
    }

    private func deleteDemo() {
        for workout in demoWorkouts {
            context.delete(workout)
        }
        try? context.save()
    }
}

/// Zahnrad-Knopf, der die Einstellungen öffnet.
struct SettingsButton: View {
    @Environment(WorkoutCoordinator.self) private var coordinator

    var body: some View {
        Button {
            coordinator.showSettings = true
        } label: {
            Image(systemName: "gearshape.fill")
        }
        .buttonStyle(IconCircleButtonStyle())
        .accessibilityLabel(L("Einstellungen", "Settings"))
    }
}

/// App-Logo als Einstellungen-Knopf auf dem Heute-Tab (Joshi, 05.11.2026, ersetzt dort das Zahnrad).
/// Die Scheibe ist selbst schon Glas, deshalb ohne zusätzlichen Glas-Kreis, nur mit Drück-Feedback.
struct LogoSettingsButton: View {
    @Environment(WorkoutCoordinator.self) private var coordinator

    var body: some View {
        Button {
            Haptics.tap()
            coordinator.showSettings = true
        } label: {
            Image("AppLogo")
                .resizable()
                .interpolation(.high)
                .frame(width: 40, height: 40)
                .clipShape(Circle())
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel(L("Einstellungen", "Settings"))
    }
}

private struct PressScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: configuration.isPressed)
    }
}
