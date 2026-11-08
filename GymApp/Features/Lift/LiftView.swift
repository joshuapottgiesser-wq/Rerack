//
//  LiftView.swift
//
//  Das Lift-Fenster für eine Übung: Gewicht und Wiederholungen einstellen, Satz abhaken,
//  Rekord erkennen, Pausentimer starten (mit Live Activity und Mitteilung) und zur nächsten Übung wechseln.
//  Am Pausenende vibriert das iPhone nur, ein eigener Hinweis-Bildschirm erscheint nicht.
//  Gespeichert wird nach jedem Satz, damit beim Beenden der App nichts verloren geht.
//

import SwiftUI
import SwiftData

/// Das Lift-Fenster: Sätze eintragen, abhaken, Pause, Rekorde.
struct LiftView: View {
    @Bindable var workout: Workout
    let history: [Workout]
    var onFinish: () -> Void
    /// Letzte Übung im Lift-Fenster entfernt: Fenster schließen, gelöscht wird danach (`WorkoutFlowView`).
    var onRemoveLast: (WorkoutExercise) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("restSeconds") private var restSeconds = 90
    @AppStorage(WeightStep.fineStepsKey) private var fineSteps = false
    /// Technik-Fotos standardmäßig eingeklappt (Joshi, 02.11.2026: Rerack richtet sich stärker an erfahrene Lifter).
    /// Wer sie einmal aufgeklappt hat, behält seine Einstellung.
    @AppStorage("hideExerciseDemo") private var hideDemo = true
    @Query private var library: [Exercise]

    @State private var current: WorkoutExercise
    @State private var weight: Double = 0
    @State private var reps: Int = 8
    /// Wiederholungen rechts, wenn die Seiten getrennt getrackt werden. `reps` ist dann links.
    @State private var repsRight: Int = 8
    /// Aktuelle Übung wird mit getrennten Seiten getrackt (Einstellung pro Übung, `ExerciseSides`).
    @State private var splitSides = false
    /// Ende der laufenden Pause. Kommt beim Erscheinen und beim Zurückholen der App aus `RestTimerService.running`,
    /// damit ein neu aufgebautes Fenster die Pause nicht verliert (Joshi, 08.11.2026).
    @State private var restEnd: Date?
    @State private var restTotal: Double = 90
    @State private var justRecord: String?
    @State private var entry: EntryKind?
    @State private var showPicker = false
    @State private var itemsBeforePicker: Set<PersistentIdentifier> = []
    @State private var confirmRemoveCurrent = false
    /// Erledigter Satz, der gerade bearbeitet wird.
    @State private var editingSet: SetEntry?
    /// Pro-Funktion, für die gerade die Paywall offen ist (nur wenn `FeatureFlags.proPaywall` an ist).
    @State private var paywallFeature: ProFeature?
    /// Bestwerte aus allen früheren Trainings. Ändert sich während des Trainings nicht,
    /// wird deshalb nur einmal pro Training berechnet statt bei jedem Tippen auf − / + oder Öffnen
    /// des Lift-Fensters. Liegt im `ProgressCache`, damit Minimieren sie nicht verwirft.
    private var historyBook: HistoryBookCache {
        ProgressCache.shared.liftHistory(for: workout)
    }

    private enum EntryKind: String, Identifiable {
        case weight, reps, repsRight
        var id: String { rawValue }
    }

    /// Schrittweite für − / + passend zum Gerät der aktuellen Übung.
    private var weightStep: Double {
        WeightStep.step(equipment: library.first { $0.name == current.name }?.equipment, fine: fineSteps)
    }

    init(workout: Workout, startItem: WorkoutExercise, history: [Workout], onFinish: @escaping () -> Void,
         onRemoveLast: @escaping (WorkoutExercise) -> Void) {
        _workout = Bindable(workout)
        self.history = history
        self.onFinish = onFinish
        self.onRemoveLast = onRemoveLast
        _current = State(initialValue: startItem)
        // Wurde die Start-Übung im Lift-Fenster entfernt, kann SwiftUI diesen init beim Schließen erneut
        // aufrufen. Dann nichts mehr von ihr lesen (gelöschte Objekte können abstürzen).
        // Die Werte hier zählen ohnehin nur beim ersten Aufbau, danach gilt der gespeicherte Zustand.
        guard !startItem.isDeleted, startItem.modelContext != nil else { return }
        let first = startItem.orderedSets.first { !$0.done }
        _weight = State(initialValue: first?.weight ?? SeedData.startWeight(for: startItem.name))
        _reps = State(initialValue: first?.reps ?? 8)
        _repsRight = State(initialValue: first?.rightReps ?? first?.reps ?? 8)
        _splitSides = State(initialValue: ExerciseSides.isSplit(startItem.name))
    }

    /// Die gerade eingestellten Werte, bei getrennten Seiten beide Seiten mit demselben Gewicht.
    private var entered: SetSides {
        splitSides
            ? SetSides(weight: weight, reps: reps, rightWeight: weight, rightReps: repsRight)
            : SetSides(weight: weight, reps: reps)
    }

    private var activeSet: SetEntry? {
        current.orderedSets.first { !$0.done }
    }

    private var nextItem: WorkoutExercise? {
        workout.orderedItems.first { !$0.isComplete && $0 !== current }
    }

    /// Bestwerte aus allen früheren Trainings (ohne das laufende), einmal pro Fenster berechnet.
    private func historyRecordBook() -> RecordBook {
        if let cached = historyBook.book {
            return cached
        }
        let base = RecordBook(workouts: history, excluding: workout)
        historyBook.book = base
        return base
    }

    /// Bestwerte aus allen früheren Trainings plus den heute schon erledigten Sätzen.
    private func recordBook() -> RecordBook {
        var book = historyRecordBook()
        for item in workout.orderedItems {
            for set in item.orderedSets where set.done {
                book.register(name: item.name, set.side)
            }
        }
        return book
    }

    var body: some View {
        let items = workout.orderedItems
        let position = (items.firstIndex { $0 === current } ?? 0) + 1

        ZStack {
            GlowBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    topBar(items: items)

                    // Train Together: Wo die anderen gerade sind. Eigene Ansicht, zeichnet dieses Fenster nicht neu.
                    TogetherPartnerBar()

                    VStack(alignment: .leading, spacing: 4) {
                        Text(Names.show(current.name))
                            .font(AppFont.title(32))
                            .foregroundStyle(Theme.fg)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                        Text(subtitle(position: position, total: items.count))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                    }

                    // Notiz zur Übung, z. B. Einstellung der Maschine (Joshi, 27.10.2026).
                    ExerciseNoteRow(exercise: current.name)
                        .id("note-" + current.name)

                    if let guide = ExerciseGuide.forExercise(current.name) {
                        ExerciseDemoCard(name: current.name, guide: guide, collapsed: $hideDemo)
                            .id(current.name)
                    }

                    banner

                    setsCard

                    if activeSet != nil {
                        // Coach (Pro): Vorschlag vor dem ersten Satz der Übung, danach nicht mehr im Weg.
                        if !current.sets.contains(where: \.done) {
                            CoachCard(exercise: current.name, step: weightStep, weight: weight,
                                      onApply: applyCoach, onLocked: { paywallFeature = .coach })
                                .id("coach-" + current.name)
                        }
                        steppers
                        if splitSides {
                            imbalanceHint
                        }
                        liftInsight
                    }

                    if restEnd != nil {
                        restCard
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
        }
        .safeAreaInset(edge: .bottom) {
            primaryAction
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
        }
        .toolbar(.hidden, for: .navigationBar)
        // Pausen-Countdown in der App: schläft bis zum Pausenende. Ändert sich `restEnd` (verlängert, übersprungen),
        // wird diese Aufgabe abgebrochen und neu gestartet. Läuft die App im Hintergrund, übernimmt die Mitteilung.
        .task(id: restEnd) {
            guard let end = restEnd else { return }
            let wait = end.timeIntervalSinceNow
            if wait > 0 {
                try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
            }
            // Pausenende: nur Vibration, die Pausen-Karte verschwindet. Den Vollbild-Hinweis
            // „Pause vorbei!“ gibt es nicht mehr (Joshi, 26.10.2026: soll komplett raus).
            if !Task.isCancelled && restEnd == end {
                Haptics.success()
                withAnimation(.snappy) {
                    restEnd = nil
                }
                RestTimerService.stop()
            }
        }
        .onAppear {
            RestTimerService.requestNotificationPermission()
            TogetherService.shared.setCurrentExercise(current.name)
            restoreRest()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { restoreRest() }
        }
        .onChange(of: restEnd) { _, end in
            TogetherService.shared.setRestEnd(end)
        }
        .sheet(item: $editingSet) { set in
            SetEditSheet(
                number: (current.orderedSets.firstIndex { $0 === set } ?? 0) + 1,
                weight: set.weight,
                reps: set.reps,
                rightReps: set.rightReps
            ) { newWeight, newReps, newRight in
                saveEdit(set, weight: newWeight, reps: newReps, rightReps: newRight)
            }
        }
        .sheet(isPresented: $showPicker, onDismiss: afterPicker) {
            ExercisePickerSheet(workout: workout, history: history)
        }
        .proPaywall($paywallFeature)
    }

    private func nextUpText() -> String {
        if let set = activeSet {
            return L("Nächster Satz: ", "Next set: ") + set.side.text
        }
        if let item = nextItem {
            return L("Nächste Übung: ", "Next exercise: ") + Names.show(item.name)
        }
        return L("Danach: Training abschließen", "Then: finish workout")
    }

    private func subtitle(position: Int, total: Int) -> String {
        let setsTotal = current.sets.count
        if let active = activeSet, let index = current.orderedSets.firstIndex(where: { $0 === active }) {
            return L("Übung \(position) von \(total) · Satz \(index + 1) von \(setsTotal)", "Exercise \(position) of \(total) · set \(index + 1) of \(setsTotal)")
        }
        return L("Übung \(position) von \(total) · alle Sätze geschafft", "Exercise \(position) of \(total) · all sets done")
    }

    // MARK: Kopfzeile

    private func topBar(items: [WorkoutExercise]) -> some View {
        HStack(spacing: 10) {
            Button {
                dismiss()
            } label: {
                Label(L("Übungen", "Exercises"), systemImage: "list.bullet")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundStyle(Theme.fg)
                    .padding(.horizontal, 12)
                    .frame(height: 44)
                    .liquidGlass(in: Capsule(), interactive: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L("Übersicht: Übungen hinzufügen oder verschieben", "Overview: add or move exercises"))

            // Eigene Ansicht: Zeichnet nur neu, wenn sich Sätze ändern, nicht bei jedem Tippen auf − / +.
            LiftProgressStrip(workout: workout, current: current)

            // Mehr-Menü: aktuelle Übung entfernen, z. B. wenn die falsche Übung gewählt wurde.
            Menu {
                // Getrennte Seiten pro Übung (Joshi, 28.10.2026). Gilt ab jetzt für jedes Training mit dieser Übung.
                // Einschalten ist Pro (Joshi, 01.11.2026), Ausschalten geht immer.
                Toggle(isOn: Binding(get: { splitSides }, set: { split in
                    if split && !ProStore.shared.isUnlocked(.splitSides) {
                        paywallFeature = .splitSides
                    } else {
                        setSplitSides(split)
                    }
                })) {
                    Label(L("Seiten getrennt tracken", "Track sides separately"), systemImage: "arrow.left.and.right")
                }
                Button(role: .destructive) {
                    if current.isStarted {
                        confirmRemoveCurrent = true
                    } else {
                        removeCurrentExercise()
                    }
                } label: {
                    Label(L("Übung entfernen", "Remove exercise"), systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.fg)
                    .frame(width: 44, height: 44)
                    .liquidGlass(in: Circle(), interactive: true)
                    .contentShape(Circle())
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .accessibilityLabel(L("Mehr", "More"))
            .confirmationDialog(L("Übung entfernen?", "Remove exercise?"), isPresented: $confirmRemoveCurrent, titleVisibility: .visible) {
                Button(L("Entfernen", "Remove"), role: .destructive) { removeCurrentExercise() }
                Button(L("Abbrechen", "Cancel"), role: .cancel) {}
            } message: {
                Text(current.doneSets.count == 1
                     ? L("1 erledigter Satz wird gelöscht.", "1 completed set will be deleted.")
                     : L("\(current.doneSets.count) erledigte Sätze werden gelöscht.", "\(current.doneSets.count) completed sets will be deleted."))
            }
        }
    }

    // MARK: Hinweis-Banner

    @ViewBuilder
    private var banner: some View {
        if let justRecord {
            HStack(spacing: 10) {
                Image(systemName: "trophy.fill")
                let paid = workout.items.flatMap(\.sets).filter(\.isRecord).count <= XP.maxRecordsPerWorkout
                Text(L("Neuer Rekord! ", "New record! ") + "\(justRecord)" + (paid ? " · +\(XP.perRecord) XP" : ""))
                    .font(.system(size: 14, weight: .heavy))
                Spacer(minLength: 0)
            }
            .foregroundStyle(Color(red: 0.16, green: 0.10, blue: 0))
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.gold))
            .transition(.scale(scale: 0.9).combined(with: .opacity))
        } else if activeSet != nil, let hint = recordHint() {
            HStack(spacing: 10) {
                Image(systemName: "trophy")
                Text(hint)
                    .font(.system(size: 14, weight: .bold))
                Spacer(minLength: 0)
            }
            .foregroundStyle(Theme.goldInk)
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.goldSoft))
        } else if let last = lastTimeText() {
            Text(last)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.track))
        }
    }

    private func recordHint() -> String? {
        let book = recordBook()
        if splitSides {
            return splitRecordHint(book)
        }
        guard book.isRecord(name: current.name, weight: weight, reps: reps) else { return nil }
        if let best = book.bestReps(name: current.name, weight: weight) {
            return L("\(reps) Wdh. mit \(Fmt.kg(weight)) kg wären ein neuer Rekord (bisher \(best))", "\(reps) reps at \(Fmt.kg(weight)) kg would be a new record (so far \(best))")
        }
        return L("\(Fmt.kg(weight)) kg wären dein neues Maximalgewicht", "\(Fmt.kg(weight)) kg would be your new max weight")
    }

    /// Rekord-Hinweis pro Seite, z. B. „Links: 11 Wdh. mit 20 kg wären ein neuer Rekord (bisher 10)“.
    private func splitRecordHint(_ book: RecordBook) -> String? {
        let sides: [(side: RecordBook.Side, name: String, reps: Int)] = [
            (.left, L("Links", "Left"), reps),
            (.right, L("Rechts", "Right"), repsRight)
        ]
        let records = sides.filter { book.isRecord(name: current.name, side: $0.side, weight: weight, reps: $0.reps) }
        guard !records.isEmpty else { return nil }
        if records.count == 2 {
            return L("Beide Seiten: \(Fmt.kg(weight)) kg wären ein neuer Rekord", "Both sides: \(Fmt.kg(weight)) kg would be a new record")
        }
        let hit = records[0]
        if let best = book.bestReps(name: current.name, side: hit.side, weight: weight) {
            return hit.name + ": " + L("\(hit.reps) Wdh. mit \(Fmt.kg(weight)) kg wären ein neuer Rekord (bisher \(best))", "\(hit.reps) reps at \(Fmt.kg(weight)) kg would be a new record (so far \(best))")
        }
        return hit.name + ": " + L("\(Fmt.kg(weight)) kg wären dein neues Maximalgewicht", "\(Fmt.kg(weight)) kg would be your new max weight")
    }

    /// Hinweis, wenn die Seiten mehr als 2 Wiederholungen auseinanderliegen (Joshi: Rep-Range ähnlich halten).
    @ViewBuilder
    private var imbalanceHint: some View {
        let difference = abs(reps - repsRight)
        if difference > 2 {
            let weaker = reps < repsRight ? L("links", "left") : L("rechts", "right")
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "arrow.left.and.right")
                    .foregroundStyle(Theme.xp)
                    .accessibilityHidden(true)
                Text(L("\(difference) Wdh. Unterschied. Versuch, beide Seiten nah beieinander zu halten: Die stärkere Seite ist das Ziel für \(weaker).",
                       "\(difference) reps apart. Try to keep both sides close: the stronger side is the target for the \(weaker) side."))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.fg)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.xpSoft))
            .transition(.opacity)
        }
    }

    // MARK: Kennzahlen zum Satz

    /// Für erfahrene Lifter (Joshi, 02.11.2026): e1RM des eingestellten Satzes, ab wie vielen Wdh. er ein
    /// Rekord wäre, und bei der Langhantel die Scheiben pro Seite. Fehlt alles, bleibt die Karte weg.
    @ViewBuilder
    private var liftInsight: some View {
        let values = entered
        let e1RM = values.weight > 0 && values.standard.reps <= BadgeMetrics.kiloMaxReps ? values.e1RM : nil
        let recordFrom = recordFloor()
        let load = isBarbell ? PlateCalculator.load(total: weight) : nil
        if e1RM != nil || recordFrom != nil || load != nil {
            VStack(alignment: .leading, spacing: 10) {
                if e1RM != nil || recordFrom != nil {
                    HStack(alignment: .top, spacing: 8) {
                        if let e1RM {
                            insightValue(L("Geschätztes 1RM", "Estimated 1RM"), Fmt.kg(e1RM) + " kg")
                        }
                        if let recordFrom {
                            insightValue(L("Rekord ab", "Record from"), L("\(recordFrom) Wdh.", "\(recordFrom) reps"))
                        }
                    }
                }
                if let load {
                    PlateRow(load: load)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(radius: 22, padding: 12)
        }
    }

    private func insightValue(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .font(AppFont.label)
                .foregroundStyle(Theme.muted)
            Text(value)
                .font(AppFont.number(22))
                .foregroundStyle(Theme.fg)
                .monospacedDigit()
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var isBarbell: Bool {
        library.first { $0.name == current.name }?.equipment == "Langhantel"
    }

    /// Ab wie vielen Wiederholungen das eingestellte Gewicht ein Rekord wäre. Bei getrennten Seiten nicht:
    /// Dort sagt der Hinweis oben, welche Seite gerade einen Rekord brächte.
    private func recordFloor() -> Int? {
        guard !splitSides, weight > 0 else { return nil }
        let book = recordBook()
        if let best = book.bestReps(name: current.name, weight: weight) { return best + 1 }
        return book.isRecord(name: current.name, weight: weight, reps: 1) ? 1 : nil
    }

    private func lastTimeText() -> String? {
        // Pro Übung nur einmal im Verlauf suchen, nicht bei jedem Tippen auf − / +.
        if let cached = historyBook.lastTime[current.name] {
            return cached
        }
        let sets = WorkoutBuilder.lastSets(for: current.name, history: history.filter { $0 !== workout })
        let text: String? = sets.isEmpty
            ? nil
            : L("Letztes Mal: ", "Last time: ") + sets.prefix(4).map(Self.shortText).joined(separator: ", ")
        historyBook.lastTime[current.name] = .some(text)
        return text
    }

    // MARK: Sätze

    private var setsCard: some View {
        let sets = current.orderedSets
        let active = activeSet
        return VStack(spacing: 2) {
            ForEach(Array(sets.enumerated()), id: \.element.id) { index, set in
                let isActive = set === active
                HStack(spacing: 12) {
                    ZStack {
                        Circle().fill(set.done ? Theme.ember : Theme.track)
                        Text("\(index + 1)")
                            .font(.system(size: 13, weight: .heavy))
                            .foregroundStyle(set.done ? Theme.onAccent : Theme.muted)
                    }
                    .frame(width: 28, height: 28)

                    Text(rowText(set: set, isActive: isActive))
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(set.done || isActive ? Theme.fg : Theme.muted)
                        .monospacedDigit()

                    if set.isRecord {
                        Image(systemName: "trophy.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.gold)
                    }

                    Spacer()

                    if set.done {
                        Image(systemName: "checkmark")
                            .font(.system(size: 17, weight: .heavy))
                            .foregroundStyle(Theme.ember)
                    } else if isActive {
                        Text(L("JETZT", "NOW"))
                            .font(.system(size: 12, weight: .heavy))
                            .foregroundStyle(Theme.ember)
                    }
                }
                .padding(.horizontal, 12)
                .frame(height: 48)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(isActive ? Theme.emberSoft : Color.clear)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(isActive ? Theme.ember : Color.clear, lineWidth: 2)
                )
                // Erledigte Sätze lassen sich antippen und nachträglich korrigieren.
                .contentShape(Rectangle())
                .onTapGesture {
                    if set.done { editingSet = set }
                }
                .contextMenu {
                    if set.done {
                        Button {
                            editingSet = set
                        } label: {
                            Label(L("Satz bearbeiten", "Edit set"), systemImage: "pencil")
                        }
                    }
                    if !set.done {
                        Button(role: .destructive) {
                            deleteSet(set)
                        } label: {
                            Label(L("Satz löschen", "Delete set"), systemImage: "trash")
                        }
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityHint(set.done ? L("Tippen zum Bearbeiten", "Tap to edit") : "")
            }

            HStack(spacing: 6) {
                Button {
                    removeLastOpenSet()
                } label: {
                    Label(L("Satz weniger", "Remove set"), systemImage: "minus")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Theme.fg)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.track))
                }
                .buttonStyle(.plain)
                .disabled(!canRemoveSet)
                .opacity(canRemoveSet ? 1 : 0.35)

                Button {
                    addSet()
                } label: {
                    Label(L("Satz mehr", "Add set"), systemImage: "plus")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Theme.fg)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.track))
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 4)
        }
        .glassCard(radius: 24, padding: 6)
    }

    private func rowText(set: SetEntry, isActive: Bool) -> String {
        if isActive { return entered.text }
        if set.done { return set.side.text }
        return "\(Fmt.kg(set.weight)) kg × …"
    }

    /// Kurzform für „Letztes Mal“: „20×10“ bzw. „20×L10/R9“.
    private static func shortText(_ set: SetEntry) -> String {
        let side = set.side
        guard side.isSplit else { return "\(Fmt.kg(side.weight))×\(side.reps)" }
        return "\(Fmt.kg(side.weight))×L\(side.left.reps)/R\(side.right.reps)"
    }

    // MARK: Stepper

    @ViewBuilder
    private var steppers: some View {
        if splitSides {
            splitSteppers
        } else {
            bothSteppers
        }
    }

    /// Getrennte Seiten: Gewicht über die volle Breite, darunter Wiederholungen links und rechts.
    private var splitSteppers: some View {
        let step = weightStep
        return VStack(spacing: 12) {
            stepperCard(
                title: L("KILO · BEIDE SEITEN", "KG · BOTH SIDES"),
                value: Fmt.kg(weight),
                hint: "± " + Fmt.kg(step) + " kg",
                minus: { changeWeight(to: weight - step) },
                plus: { changeWeight(to: weight + step) },
                minusLabel: L("\(Fmt.kg(step)) kg weniger", "\(Fmt.kg(step)) kg less"),
                plusLabel: L("\(Fmt.kg(step)) kg mehr", "\(Fmt.kg(step)) kg more"),
                editLabel: L("Gewicht eintippen", "Type weight"),
                onEdit: { entry = .weight }
            )
            HStack(spacing: 12) {
                stepperCard(
                    title: L("LINKS", "LEFT"),
                    value: "\(reps)",
                    hint: L("Wiederholungen", "reps"),
                    minus: { reps = InputLimits.reps(reps - 1) },
                    plus: { reps = InputLimits.reps(reps + 1) },
                    minusLabel: L("Links eine Wiederholung weniger", "Left: one rep less"),
                    plusLabel: L("Links eine Wiederholung mehr", "Left: one rep more"),
                    editLabel: L("Wiederholungen links eintippen", "Type reps left"),
                    onEdit: { entry = .reps }
                )
                stepperCard(
                    title: L("RECHTS", "RIGHT"),
                    value: "\(repsRight)",
                    hint: L("Wiederholungen", "reps"),
                    minus: { repsRight = InputLimits.reps(repsRight - 1) },
                    plus: { repsRight = InputLimits.reps(repsRight + 1) },
                    minusLabel: L("Rechts eine Wiederholung weniger", "Right: one rep less"),
                    plusLabel: L("Rechts eine Wiederholung mehr", "Right: one rep more"),
                    editLabel: L("Wiederholungen rechts eintippen", "Type reps right"),
                    onEdit: { entry = .repsRight }
                )
            }
        }
        .sheet(item: $entry) { kind in
            entrySheet(kind)
        }
    }

    private var bothSteppers: some View {
        let step = weightStep
        return HStack(spacing: 12) {
            stepperCard(
                title: L("KILO", "KG"),
                value: Fmt.kg(weight),
                hint: "± " + Fmt.kg(step) + " kg",
                minus: { changeWeight(to: weight - step) },
                plus: { changeWeight(to: weight + step) },
                minusLabel: L("\(Fmt.kg(step)) kg weniger", "\(Fmt.kg(step)) kg less"),
                plusLabel: L("\(Fmt.kg(step)) kg mehr", "\(Fmt.kg(step)) kg more"),
                editLabel: L("Gewicht eintippen", "Type weight"),
                onEdit: { entry = .weight }
            )
            stepperCard(
                title: L("WIEDERHOLUNGEN", "REPS"),
                value: "\(reps)",
                hint: L("tippen zum Eingeben", "tap to type"),
                minus: { reps = InputLimits.reps(reps - 1) },
                plus: { reps = InputLimits.reps(reps + 1) },
                minusLabel: L("Eine Wiederholung weniger", "One rep less"),
                plusLabel: L("Eine Wiederholung mehr", "One rep more"),
                editLabel: L("Wiederholungen eintippen", "Type reps"),
                onEdit: { entry = .reps }
            )
        }
        .sheet(item: $entry) { kind in
            entrySheet(kind)
        }
    }

    @ViewBuilder
    private func entrySheet(_ kind: EntryKind) -> some View {
        switch kind {
        case .weight:
            NumberEntrySheet(title: L("Gewicht", "Weight"), unit: "kg", initialValue: Fmt.kg(weight), allowsDecimal: true) { value in
                changeWeight(to: value)
            }
        case .reps:
            NumberEntrySheet(title: splitSides ? L("Wiederholungen links", "Reps left") : L("Wiederholungen", "Reps"),
                             unit: L("Wdh.", "reps"), initialValue: "\(reps)", allowsDecimal: false) { value in
                reps = InputLimits.reps(Int(value.rounded()))
            }
        case .repsRight:
            NumberEntrySheet(title: L("Wiederholungen rechts", "Reps right"), unit: L("Wdh.", "reps"), initialValue: "\(repsRight)", allowsDecimal: false) { value in
                repsRight = InputLimits.reps(Int(value.rounded()))
            }
        }
    }

    private func stepperCard(title: String, value: String, hint: String, minus: @escaping () -> Void, plus: @escaping () -> Void, minusLabel: String, plusLabel: String, editLabel: String, onEdit: @escaping () -> Void) -> some View {
        VStack(spacing: 8) {
            Text(title)
                .font(.system(size: 12, weight: .bold))
                .tracking(0.6)
                .foregroundStyle(Theme.muted)
            // Auf die Zahl tippen öffnet den Ziffernblock.
            Button(action: onEdit) {
                VStack(spacing: 0) {
                    Text(value)
                        .font(AppFont.number(46))
                        .foregroundStyle(Theme.fg)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text(hint)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(editLabel)
            .accessibilityValue(value)

            HStack(spacing: 10) {
                RepeatStepButton(symbol: "−", accessibilityText: minusLabel) {
                    withAnimation(.snappy) { minus() }
                }
                RepeatStepButton(symbol: "+", accessibilityText: plusLabel) {
                    withAnimation(.snappy) { plus() }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .glassCard(radius: 24, padding: 12)
    }

    // MARK: Pause

    private var restCard: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { timeline in
            restRow(remaining: max(0, (restEnd ?? timeline.date).timeIntervalSince(timeline.date)))
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L("Pausentimer", "Rest timer"))
    }

    private func restRow(remaining: Double) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                ZStack {
                    Circle().stroke(Theme.track, lineWidth: 5)
                    Circle()
                        .trim(from: 0, to: restTotal > 0 ? remaining / restTotal : 0)
                        .stroke(Theme.xp, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                .frame(width: 46, height: 46)

                VStack(alignment: .leading, spacing: 0) {
                    Text(Fmt.duration(remaining.rounded(.up)))
                        .font(AppFont.number(30))
                        .foregroundStyle(Theme.fg)
                        .monospacedDigit()
                        .contentTransition(.numericText(countsDown: true))
                    Text(L("Pause", "Rest"))
                        .font(AppFont.label)
                        .foregroundStyle(Theme.muted)
                }

                Spacer()

                Button(L("Überspringen", "Skip")) {
                    skipRest()
                }
                .font(.system(size: 14, weight: .bold))
                .buttonStyle(.bordered)
                .tint(Theme.fg)
            }

            HStack(spacing: 8) {
                restAdjustButton(seconds: -15, title: "− 15 s", label: L("Pause um 15 Sekunden verkürzen", "Shorten rest by 15 seconds"))
                restAdjustButton(seconds: 15, title: "+ 15 s", label: L("Pause um 15 Sekunden verlängern", "Extend rest by 15 seconds"))
            }
        }
        .glassCard(radius: 22, padding: 12)
    }

    private func restAdjustButton(seconds: Double, title: String, label: String) -> some View {
        Button {
            adjustRest(by: seconds)
        } label: {
            Text(title)
                .font(.system(size: 15, weight: .heavy))
                .foregroundStyle(Theme.fg)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.track))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    /// Pause verlängern (+) oder verkürzen (−). Fällt sie auf 0, ist sie vorbei.
    private func adjustRest(by seconds: Double) {
        guard let end = restEnd else { return }
        Haptics.tap()
        let newEnd = end.addingTimeInterval(seconds)
        if newEnd.timeIntervalSinceNow <= 1 {
            skipRest()
            return
        }
        restEnd = newEnd
        restTotal = max(restTotal + seconds, newEnd.timeIntervalSinceNow)
        RestTimerService.update(end: newEnd, total: restTotal, exercise: Names.show(current.name), nextUp: nextUpText())
    }

    /// Laufende Pause zurückholen (Fenster neu aufgebaut, App aus dem Hintergrund zurück) bzw. eine
    /// im Hintergrund abgelaufene Pause schließen. Der Schlaf-Task oben verlässt sich auf `Task.sleep`,
    /// das während gesperrtem iPhone nicht immer rechtzeitig aufwacht.
    private func restoreRest() {
        if let saved = RestTimerService.running {
            if restEnd.map({ abs($0.timeIntervalSince(saved.end)) > 0.5 }) ?? true {
                restTotal = saved.total
                restEnd = saved.end
            }
        } else if let end = restEnd, end.timeIntervalSinceNow <= 0.5 {
            withAnimation(.snappy) {
                restEnd = nil
            }
            RestTimerService.stop()
        }
    }

    private func skipRest() {
        restEnd = nil
        RestTimerService.stop()
    }

    // MARK: Hauptaktion

    @ViewBuilder
    private var primaryAction: some View {
        if activeSet != nil {
            Button {
                completeSet()
            } label: {
                Label(L("Satz geschafft", "Set done"), systemImage: "checkmark")
            }
            .buttonStyle(ChunkyButtonStyle())
        } else if let next = nextItem {
            VStack(spacing: 6) {
                Button {
                    switchTo(next)
                } label: {
                    HStack {
                        Text(L("Weiter: ", "Next: ") + Names.show(next.name)).lineLimit(1)
                        Spacer()
                        Image(systemName: "arrow.right")
                            .font(.system(size: 18, weight: .heavy))
                    }
                    .padding(.horizontal, 22)
                }
                .buttonStyle(ChunkyButtonStyle())

                secondaryButton(L("Andere Übung hinzufügen", "Add another exercise"), systemImage: "plus") {
                    openPicker()
                }
            }
        } else {
            // Alles geschafft: Weitermachen ist der Hauptweg, Abschließen der zweite.
            VStack(spacing: 8) {
                Button {
                    openPicker()
                } label: {
                    Label(L("Nächste Übung hinzufügen", "Add next exercise"), systemImage: "plus")
                }
                .buttonStyle(ChunkyButtonStyle())

                secondaryButton(L("Training abschließen", "Finish workout"), systemImage: "flag.checkered") {
                    onFinish()
                }
            }
        }
    }

    private func secondaryButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Theme.fg)
                .frame(maxWidth: .infinity, minHeight: 48)
                .liquidGlass(in: Capsule(), interactive: true)
        }
        .buttonStyle(.plain)
    }

    /// Übungsauswahl direkt aus dem Lift-Fenster öffnen; danach geht es mit der neuen Übung weiter.
    private func openPicker() {
        Haptics.tap()
        itemsBeforePicker = Set(workout.items.map(\.persistentModelID))
        showPicker = true
    }

    private func afterPicker() {
        let added = workout.orderedItems.filter { !itemsBeforePicker.contains($0.persistentModelID) && !$0.isComplete }
        if let first = added.first {
            switchTo(first)
        }
        itemsBeforePicker = []
    }

    // MARK: Aktionen

    // Rekord wird VOR dem Speichern des Satzes geprüft, gegen alle früheren Trainings plus die heutigen erledigten Sätze.
    private func completeSet() {
        guard let set = activeSet else { return }
        let book = recordBook()
        let values = entered
        let record = book.isRecord(name: current.name, values)

        withAnimation(.snappy) {
            set.weight = weight
            set.reps = reps
            set.rightWeight = values.rightWeight
            set.rightReps = values.rightReps
            set.isRecord = record
            set.done = true
            set.completedAt = .now
            justRecord = record ? values.text : nil
        }

        if record {
            Haptics.success()
        } else {
            Haptics.medium()
        }

        if let next = activeSet {
            // Der nächste Satz hat das Gewicht schon, wenn es vorher verstellt wurde (`changeWeight`).
            load(next)
        }
        let end = Date.now.addingTimeInterval(Double(restSeconds))
        restTotal = Double(restSeconds)
        restEnd = end
        try? context.save()
        RestTimerService.start(workoutTitle: Names.show(workout.title), exercise: Names.show(current.name), end: end,
                               total: restTotal, nextUp: nextUpText())
    }

    /// Übernimmt die Korrektur eines erledigten Satzes. Der Pausentimer bleibt unberührt und läuft weiter.
    private func saveEdit(_ set: SetEntry, weight newWeight: Double, reps newReps: Int, rightReps newRight: Int?) {
        set.weight = InputLimits.weight(newWeight)
        set.reps = InputLimits.reps(newReps)
        if let newRight {
            set.rightWeight = set.weight
            set.rightReps = InputLimits.reps(newRight)
        }
        recomputeSessionRecords()
        justRecord = nil
        try? context.save()
        Haptics.success()
    }

    /// Rekord-Markierungen aller erledigten Sätze dieses Trainings neu setzen, in der Reihenfolge,
    /// in der sie abgehakt wurden. Nötig, weil eine Korrektur einen Rekord erzeugen oder aufheben kann.
    private func recomputeSessionRecords() {
        var book = historyRecordBook()
        let done = workout.items
            .flatMap { item in item.sets.filter(\.done).map { (name: item.name, set: $0) } }
            .sorted { ($0.set.completedAt ?? .distantPast) < ($1.set.completedAt ?? .distantPast) }
        for entry in done {
            let record = book.isRecord(name: entry.name, entry.set.side)
            if entry.set.isRecord != record {
                entry.set.isRecord = record
            }
            book.register(name: entry.name, entry.set.side)
        }
    }

    /// Entfernt die aktuelle Übung samt Sätzen. Gibt es weitere Übungen, geht es mit der nächsten weiter,
    /// sonst zurück zur Übersicht. Der Pausentimer läuft unverändert weiter.
    private func removeCurrentExercise() {
        let removed = current
        let next = nextItem ?? workout.orderedItems.first { $0 !== removed }
        if let next {
            // Erst wechseln, dann löschen, damit die Ansicht nie auf eine gelöschte Übung zugreift.
            switchTo(next)
            delete(removed)
        } else {
            // Letzte Übung: Fenster schließen, gelöscht wird erst, wenn es weg ist (vorher fest 0,45 s gewartet).
            onRemoveLast(removed)
        }
    }

    private func delete(_ item: WorkoutExercise) {
        withAnimation(.snappy) {
            workout.items.removeAll { $0 === item }
            context.delete(item)
            workout.renumber(workout.orderedItems)
        }
        try? context.save()
    }

    private func switchTo(_ item: WorkoutExercise) {
        Haptics.tap()
        TogetherService.shared.setCurrentExercise(item.name)
        withAnimation(.snappy) {
            current = item
            justRecord = nil
            splitSides = ExerciseSides.isSplit(item.name)
            if let first = item.orderedSets.first(where: { !$0.done }) {
                load(first)
            } else {
                weight = SeedData.startWeight(for: item.name)
                reps = 8
                repsRight = 8
            }
        }
    }

    /// Gewicht des aktuellen Satzes ändern (− / +, Gedrückthalten, Eintippen). Die folgenden offenen Sätze
    /// ändern sich um denselben Betrag mit (Joshi, 30.10.2026: wer im ersten Satz erhöht, will das meist auch
    /// im zweiten). Um den Betrag statt auf denselben Wert, damit geplante Pyramiden erhalten bleiben; bei
    /// gleich schweren Sätzen ist das Ergebnis dasselbe. Erledigte Sätze bleiben unberührt.
    /// Gespeichert wird beim nächsten Abhaken, nicht bei jedem Tippen.
    private func changeWeight(to value: Double) {
        let newWeight = InputLimits.weight(value)
        let delta = newWeight - weight
        weight = newWeight
        guard delta != 0, let active = activeSet else { return }
        // Auch der aktuelle Satz merkt sich das Gewicht, damit es beim Wechsel zu einer anderen Übung
        // und zurück nicht auf den alten Plan springt.
        active.weight = newWeight
        if active.rightWeight != nil {
            active.rightWeight = newWeight
        }
        let following = current.orderedSets.drop(while: { $0 !== active }).dropFirst()
        for set in following where !set.done {
            set.weight = InputLimits.weight(set.weight + delta)
            if set.rightWeight != nil {
                set.rightWeight = set.weight
            }
        }
    }

    /// Coach-Vorschlag übernehmen: Gewicht wie mit − / + (die folgenden Sätze ziehen mit).
    /// Wiederholungen bleiben, es gilt: so viele wie möglich.
    private func applyCoach(_ suggestion: CoachSuggestion) {
        changeWeight(to: suggestion.weight)
    }

    /// Werte eines offenen Satzes in die Stepper übernehmen.
    private func load(_ set: SetEntry) {
        weight = set.weight
        reps = set.reps
        repsRight = set.rightReps ?? set.reps
    }

    /// Getrennte Seiten für diese Übung ein- oder ausschalten. Gilt für die offenen Sätze und alle
    /// künftigen Trainings mit dieser Übung. Erledigte Sätze bleiben, wie sie sind.
    private func setSplitSides(_ split: Bool) {
        Haptics.tap()
        ExerciseSides.set(current.name, split: split)
        withAnimation(.snappy) {
            splitSides = split
            for set in current.sets where !set.done {
                if split {
                    // Beide Seiten starten mit demselben Wert.
                    set.rightWeight = set.weight
                    set.rightReps = set.reps
                } else {
                    set.rightWeight = nil
                    set.rightReps = nil
                }
            }
            if split {
                repsRight = reps
            }
        }
        try? context.save()
    }

    private func addSet() {
        let last = current.orderedSets.last
        let set = SetEntry(index: (last?.index ?? -1) + 1, weight: last?.weight ?? weight, reps: last?.reps ?? reps)
        if splitSides {
            set.rightWeight = set.weight
            set.rightReps = last?.rightReps ?? last?.reps ?? repsRight
        }
        withAnimation(.snappy) {
            current.sets.append(set)
            if activeSet === set {
                load(set)
            }
        }
        Haptics.tap()
    }

    /// Ein Satz weniger geht nur bei noch offenen Sätzen, und mindestens einer bleibt übrig.
    private var canRemoveSet: Bool {
        current.sets.count > 1 && current.sets.contains { !$0.done }
    }

    /// Entfernt den letzten noch nicht erledigten Satz.
    private func removeLastOpenSet() {
        guard canRemoveSet, let last = current.orderedSets.last(where: { !$0.done }) else { return }
        deleteSet(last)
        Haptics.tap()
    }

    private func deleteSet(_ set: SetEntry) {
        withAnimation(.snappy) {
            current.sets.removeAll { $0 === set }
            context.delete(set)
            for (index, entry) in current.orderedSets.enumerated() {
                entry.index = index
            }
            if let active = activeSet {
                load(active)
            }
        }
    }
}

/// Fortschrittsleiste der Übungen und XP-Vorschau oben im Lift-Fenster.
/// Eigene Ansicht (29.10.2026), damit sie nur neu zeichnet, wenn sich Sätze ändern: SwiftUI rechnet eine
/// Unteransicht nur neu, wenn sich ihre Eingaben oder die gelesenen Daten ändern. Vorher lief diese Rechnung
/// (alle Sätze des Trainings durchgehen) bei jedem Tippen auf − / + mit.
private struct LiftProgressStrip: View {
    let workout: Workout
    let current: WorkoutExercise

    var body: some View {
        let items = workout.orderedItems
        let sessionSets = workout.doneSetCount
        let sessionRecords = workout.items.flatMap(\.sets).filter(\.isRecord).count
        // Vorschau ohne Trainings-Bonus, Wochenziel, Quests und Muscle Memory. Die genaue Rechnung kommt im Abschluss.
        let xp = min(sessionSets, XP.maxSetsPerWorkout) * XP.perSet + min(sessionRecords, XP.maxRecordsPerWorkout) * XP.perRecord

        HStack(spacing: 10) {
            HStack(spacing: 4) {
                ForEach(items) { item in
                    Capsule()
                        .fill(item.isComplete ? Theme.ember : Theme.track)
                        .overlay(alignment: .leading) {
                            if item === current && !item.isComplete {
                                GeometryReader { geo in
                                    Capsule()
                                        .fill(Theme.ember)
                                        .frame(width: geo.size.width * Double(item.doneSets.count) / Double(max(item.sets.count, 1)))
                                }
                            }
                        }
                        .frame(height: 8)
                        .frame(maxWidth: item === current ? CGFloat.infinity : 18)
                }
            }
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)

            Pill(text: "+\(xp) XP", background: Theme.track)
        }
    }
}

/// Hält die Rekordliste der früheren Trainings für die Dauer des Lift-Fensters.
/// Eine Klasse, damit das Füllen beim ersten Zugriff kein Neuzeichnen auslöst.
final class HistoryBookCache {
    var book: RecordBook?
    /// „Letztes Mal: …“ pro Übung. `.some(nil)` heißt: schon gesucht, nichts gefunden.
    var lastTime: [String: String?] = [:]
}
