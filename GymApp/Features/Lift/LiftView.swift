//
//  LiftView.swift
//
//  Das Lift-Fenster für eine Übung: Gewicht und Wiederholungen einstellen, Satz abhaken,
//  Rekord erkennen, Pausentimer starten (mit Live Activity und Mitteilung) und zur nächsten Übung wechseln.
//  Gespeichert wird nach jedem Satz, damit beim Beenden der App nichts verloren geht.
//

import SwiftUI
import SwiftData

/// Das Lift-Fenster: Sätze eintragen, abhaken, Pause, Rekorde.
struct LiftView: View {
    @Bindable var workout: Workout
    let history: [Workout]
    var onFinish: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @AppStorage("restSeconds") private var restSeconds = 90
    @AppStorage(WeightStep.fineStepsKey) private var fineSteps = false
    @AppStorage("hideExerciseDemo") private var hideDemo = false
    @Query private var library: [Exercise]

    @State private var current: WorkoutExercise
    @State private var weight: Double = 0
    @State private var reps: Int = 8
    @State private var restEnd: Date?
    @State private var restTotal: Double = 90
    @State private var justRecord: String?
    @State private var showRestDone = false
    @State private var entry: EntryKind?
    @State private var showPicker = false
    @State private var itemsBeforePicker: Set<PersistentIdentifier> = []
    /// Bestwerte aus allen früheren Trainings. Ändert sich während des Trainings nicht,
    /// wird deshalb nur einmal berechnet statt bei jedem Tippen auf − / +.
    @State private var historyBook = HistoryBookCache()

    private enum EntryKind: String, Identifiable {
        case weight, reps
        var id: String { rawValue }
    }

    /// Schrittweite für − / + passend zum Gerät der aktuellen Übung.
    private var weightStep: Double {
        WeightStep.step(equipment: library.first { $0.name == current.name }?.equipment, fine: fineSteps)
    }

    init(workout: Workout, startItem: WorkoutExercise, history: [Workout], onFinish: @escaping () -> Void) {
        _workout = Bindable(workout)
        self.history = history
        self.onFinish = onFinish
        _current = State(initialValue: startItem)
        let first = startItem.orderedSets.first { !$0.done }
        _weight = State(initialValue: first?.weight ?? SeedData.startWeight(for: startItem.name))
        _reps = State(initialValue: first?.reps ?? 8)
    }

    private var activeSet: SetEntry? {
        current.orderedSets.first { !$0.done }
    }

    private var nextItem: WorkoutExercise? {
        workout.orderedItems.first { !$0.isComplete && $0 !== current }
    }

    /// Bestwerte aus allen früheren Trainings plus den heute schon erledigten Sätzen.
    private func recordBook() -> RecordBook {
        let base: RecordBook
        if let cached = historyBook.book {
            base = cached
        } else {
            base = RecordBook(workouts: history, excluding: workout)
            historyBook.book = base
        }
        var book = base
        for item in workout.orderedItems {
            for set in item.orderedSets where set.done {
                book.register(name: item.name, weight: set.weight, reps: set.reps)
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

                    if let guide = ExerciseGuide.forExercise(current.name) {
                        ExerciseDemoCard(name: current.name, guide: guide, collapsed: $hideDemo)
                            .id(current.name)
                    }

                    banner

                    setsCard

                    if activeSet != nil {
                        steppers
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

            if showRestDone {
                RestDoneOverlay(nextUp: nextUpText()) {
                    withAnimation(.easeOut(duration: 0.25)) {
                        showRestDone = false
                    }
                }
                .transition(.opacity.combined(with: .scale(scale: 1.05)))
                .zIndex(2)
            }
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
            if !Task.isCancelled && restEnd == end {
                Haptics.success()
                restEnd = nil
                RestTimerService.stop()
                withAnimation(.spring(response: 0.45, dampingFraction: 0.7)) {
                    showRestDone = true
                }
            }
        }
        .onAppear {
            RestTimerService.requestNotificationPermission()
        }
        .sheet(isPresented: $showPicker, onDismiss: afterPicker) {
            ExercisePickerSheet(workout: workout, history: history)
        }
    }

    private func nextUpText() -> String {
        if let set = activeSet {
            return L("Nächster Satz: ", "Next set: ") + "\(Fmt.kg(set.weight)) kg × \(set.reps)"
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
        let sessionSets = workout.doneSetCount
        let sessionRecords = workout.items.flatMap(\.sets).filter(\.isRecord).count
        // Vorschau ohne Trainings-Bonus, Wochenziel, Quests und Muscle Memory. Die genaue Rechnung kommt im Abschluss.
        let xp = min(sessionSets, XP.maxSetsPerWorkout) * XP.perSet + min(sessionRecords, XP.maxRecordsPerWorkout) * XP.perRecord

        return HStack(spacing: 10) {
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

            Pill(text: "+\(xp) XP", background: Theme.violetSoft)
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
        guard book.isRecord(name: current.name, weight: weight, reps: reps) else { return nil }
        if let best = book.bestReps(name: current.name, weight: weight) {
            return L("\(reps) Wdh. mit \(Fmt.kg(weight)) kg wären ein neuer Rekord (bisher \(best))", "\(reps) reps at \(Fmt.kg(weight)) kg would be a new record (so far \(best))")
        }
        return L("\(Fmt.kg(weight)) kg wären dein neues Maximalgewicht", "\(Fmt.kg(weight)) kg would be your new max weight")
    }

    private func lastTimeText() -> String? {
        // Pro Übung nur einmal im Verlauf suchen, nicht bei jedem Tippen auf − / +.
        if let cached = historyBook.lastTime[current.name] {
            return cached
        }
        let sets = WorkoutBuilder.lastSets(for: current.name, history: history.filter { $0 !== workout })
        let text: String? = sets.isEmpty
            ? nil
            : L("Letztes Mal: ", "Last time: ") + sets.prefix(4).map { "\(Fmt.kg($0.weight))×\($0.reps)" }.joined(separator: ", ")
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
                            .foregroundStyle(set.done ? Color.white : Theme.muted)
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
                .contextMenu {
                    if !set.done {
                        Button(role: .destructive) {
                            deleteSet(set)
                        } label: {
                            Label(L("Satz löschen", "Delete set"), systemImage: "trash")
                        }
                    }
                }
                .accessibilityElement(children: .combine)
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
        if isActive { return "\(Fmt.kg(weight)) kg × \(reps)" }
        if set.done { return "\(Fmt.kg(set.weight)) kg × \(set.reps)" }
        return "\(Fmt.kg(set.weight)) kg × …"
    }

    // MARK: Stepper

    private var steppers: some View {
        let step = weightStep
        return HStack(spacing: 12) {
            stepperCard(
                title: L("KILO", "KG"),
                value: Fmt.kg(weight),
                hint: "± " + Fmt.kg(step) + " kg",
                minus: { weight = InputLimits.weight(weight - step) },
                plus: { weight = InputLimits.weight(weight + step) },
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
            switch kind {
            case .weight:
                NumberEntrySheet(title: L("Gewicht", "Weight"), unit: "kg", initialValue: Fmt.kg(weight), allowsDecimal: true) { value in
                    weight = InputLimits.weight(value)
                }
            case .reps:
                NumberEntrySheet(title: L("Wiederholungen", "Reps"), unit: L("Wdh.", "reps"), initialValue: "\(reps)", allowsDecimal: false) { value in
                    reps = InputLimits.reps(Int(value.rounded()))
                }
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
                        .stroke(Theme.violet, style: StrokeStyle(lineWidth: 5, lineCap: .round))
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
        RestTimerService.update(end: newEnd, exercise: Names.show(current.name), nextUp: nextUpText())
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
        showRestDone = false
        let book = recordBook()
        let record = book.isRecord(name: current.name, weight: weight, reps: reps)

        withAnimation(.snappy) {
            set.weight = weight
            set.reps = reps
            set.isRecord = record
            set.done = true
            set.completedAt = .now
            justRecord = record ? "\(Fmt.kg(weight)) kg × \(reps)" : nil
        }

        if record {
            Haptics.success()
        } else {
            Haptics.medium()
        }

        if let next = activeSet {
            // Nächster Satz übernimmt das gerade benutzte Gewicht, wenn er gleich geplant war.
            weight = next.weight
            reps = next.reps
        }
        let end = Date.now.addingTimeInterval(Double(restSeconds))
        restTotal = Double(restSeconds)
        restEnd = end
        try? context.save()
        RestTimerService.start(workoutTitle: Names.show(workout.title), exercise: Names.show(current.name), end: end, nextUp: nextUpText())
    }

    private func switchTo(_ item: WorkoutExercise) {
        Haptics.tap()
        withAnimation(.snappy) {
            current = item
            justRecord = nil
            let first = item.orderedSets.first { !$0.done }
            weight = first?.weight ?? SeedData.startWeight(for: item.name)
            reps = first?.reps ?? 8
        }
    }

    private func addSet() {
        let last = current.orderedSets.last
        let set = SetEntry(index: (last?.index ?? -1) + 1, weight: last?.weight ?? weight, reps: last?.reps ?? reps)
        withAnimation(.snappy) {
            current.sets.append(set)
            if activeSet === set {
                weight = set.weight
                reps = set.reps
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
                weight = active.weight
                reps = active.reps
            }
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
