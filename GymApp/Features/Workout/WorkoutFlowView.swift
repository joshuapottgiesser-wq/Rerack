//
//  WorkoutFlowView.swift
//
//  Rahmen um ein laufendes Training: Übersicht → Lift-Fenster → Abschluss.
//  Das Lift-Fenster liegt seit 30.10.2026 als eigenes Fenster über der Übersicht (vorher eine Seite im
//  selben Navigationsstapel). Joshi: Einmal nach unten wischen soll zur Übersicht führen, erst ein zweites
//  Mal minimiert das Training. Genau so verhalten sich zwei übereinanderliegende Fenster in iOS.
//  `finish()` räumt offene Sätze auf, schließt das Training ab und baut die Zusammenfassung
//  aus dem Stand vor und nach dem Training (`WorkoutSummary`), dazu die neu freigeschalteten Abzeichen fürs
//  Pop-up im Abschluss (04.11.2026).
//

import SwiftUI
import SwiftData

/// Hält den kompletten Ablauf eines laufenden Trainings zusammen:
/// Übersicht → Lift-Fenster → Abschluss.
struct WorkoutFlowView: View {
    @Bindable var workout: Workout

    @Environment(\.modelContext) private var context
    @Environment(WorkoutCoordinator.self) private var coordinator
    /// Abgeschlossene Trainings (Verlauf), einmal beim Öffnen gelesen. Vorher eine `@Query`: Die las nach
    /// jedem Speichern (jeder abgehakte Satz, jede Korrektur) den ganzen Verlauf neu und zeichnete das
    /// komplette Trainingsfenster neu (Joshi, 29.10.2026: Training „nicht 100 % clean und schnell“).
    /// Während eines Trainings ändert sich der Verlauf nicht, deshalb reicht einmal.
    @State private var finished: [Workout]
    @AppStorage("weeklyGoal") private var weeklyGoal = 3

    /// Übung, deren Lift-Fenster gerade offen ist. `nil` = Übersicht.
    @State private var liftItem: WorkoutExercise?
    /// Übung, die nach dem Schließen des Lift-Fensters gelöscht wird (letzte Übung im Lift-Fenster entfernt).
    /// Erst nach dem Schließen, damit das Fenster nie auf eine gelöschte Übung zugreift.
    @State private var pendingRemoval: WorkoutExercise?
    @State private var summary: WorkoutSummary?

    init(workout: Workout) {
        _workout = Bindable(workout)
        _finished = State(initialValue: Self.loadHistory(workout.modelContext))
    }

    var body: some View {
        ZStack {
            NavigationStack {
                WorkoutOverviewView(
                    workout: workout,
                    history: finished,
                    onOpen: { item in
                        // Sofort melden: Ab jetzt darf eine fremde Änderung diese Übung nicht mehr löschen.
                        TogetherService.shared.setCurrentExercise(item.name)
                        liftItem = item
                    },
                    onFinish: finish,
                    onDiscard: discard
                )
                .sheet(item: $liftItem, onDismiss: {
                    TogetherService.shared.setCurrentExercise(nil)
                    removePending()
                }) { item in
                    LiftView(workout: workout, startItem: item, history: finished, onFinish: finish,
                             onRemoveLast: { removed in
                                 pendingRemoval = removed
                                 liftItem = nil
                             })
                    // Fenster bekommen die Umgebung nicht in jedem Fall mit, deshalb ausdrücklich weitergeben.
                    .environment(coordinator)
                    .environment(\.solidCards, FeatureFlags.solidWorkoutCards)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
                }
            }

            if let summary {
                WorkoutSummaryView(summary: summary) {
                    TogetherService.shared.leave()
                    coordinator.close()
                }
                .transition(.move(edge: .bottom))
                .zIndex(1)
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.86), value: summary != nil)
        // Auf dem Abschluss-Bildschirm nicht wegwischen, dort schließt „Weiter“.
        .interactiveDismissDisabled(summary != nil)
        // Feste Karten statt Glas im Training (siehe `FeatureFlags.solidWorkoutCards`).
        .environment(\.solidCards, FeatureFlags.solidWorkoutCards)
        // Train Together: Änderungen am Training melden. Tut ohne Sitzung nichts.
        .background(TogetherSync(workout: workout))
    }

    private func finish() {
        // Ein noch laufender Cardio-Timer endet mit dem Training und wird gespeichert (zählt für die
        // Cardio-Quest, auch wenn das Training selbst ohne Sätze verworfen wird).
        finishCardio()
        guard workout.doneSetCount > 0 else {
            discard()
            return
        }
        // Reihenfolge ist wichtig: erst den Stand VOR dem Training merken, dann aufräumen und abschließen,
        // dann den Stand NACH dem Training rechnen. Aus beiden entsteht die Zusammenfassung (XP, Level-Aufstieg).
        let others = finished.filter { $0 !== workout }
        // Stand vor dem Training: meist schon im Zwischenspeicher, weil das Dashboard ihn berechnet hat.
        let before = ProgressCache.shared.engine(workouts: others, weeklyGoal: weeklyGoal)

        // Das Aufräumen gleich darf bei Train Together nicht als „Übung entfernt“ beim anderen ankommen.
        TogetherService.shared.workoutWillFinish()

        // Offene Sätze und leere Übungen aufräumen.
        let openSets = workout.items.flatMap { $0.sets.filter { !$0.done } }
        for item in workout.items {
            item.sets.removeAll { !$0.done }
        }
        openSets.forEach { context.delete($0) }
        let emptyItems = workout.items.filter { $0.sets.isEmpty }
        workout.items.removeAll { $0.sets.isEmpty }
        emptyItems.forEach { context.delete($0) }
        workout.renumber(workout.orderedItems)

        workout.finishedAt = .now
        try? context.save()
        RestTimerService.stop()
        // Training vorbei: Instagram & Co. werden nicht mehr umgeleitet.
        TrainingSession.ended()
        Task { await CrewService.shared.publishLiveStatus() }
        TogetherService.shared.workoutDidFinish()
        // Crew: Eigenen Stand schreiben. Ohne Netz holt das der nächste Abgleich nach.
        Task { await CrewService.shared.refreshIfHasCrews() }

        // Stand NACH dem Training über den Zwischenspeicher: Liest nur dieses eine Training neu,
        // alle anderen kommen als fertige Kopie. Vorher wurde hier der ganze Verlauf neu gelesen
        // (~0,5 s bei 336 Trainings) und danach beim Dashboard gleich noch einmal, weil `invalidate()`
        // den Speicher geleert hat. Das Ergebnis passt genau zur Trainingsliste, die das Dashboard
        // danach anfragt, also wird dort nichts mehr neu gerechnet.
        let after = ProgressCache.shared.engine(workouts: others + [workout], weeklyGoal: weeklyGoal)
        liftItem = nil
        summary = WorkoutSummary.make(workout: workout, before: before, after: after)
        Haptics.success()
        // Neue Abzeichen erst nach dem Einblenden des Abschlusses rechnen (Katalog zweimal durchrechnen kostet
        // etwas), das Pop-up kommt ohnehin erst nach dem XP-Hochzählen (`BadgeUnlockView`).
        Task { @MainActor in
            await Task.yield()
            summary?.newBadges = BadgeCatalog.newlyUnlocked(before: before, after: after)
        }
    }

    /// Alle abgeschlossenen Trainings, älteste zuerst (wie vorher die `@Query`).
    /// Hinweis: SwiftUI kann `init` öfter aufrufen, `State(initialValue:)` zählt aber nur beim ersten Mal.
    /// Das Lesen kostet dann trotzdem kurz Zeit, passiert aber nur, wenn RootView neu zeichnet, nicht bei jedem Satz.
    private static func loadHistory(_ context: ModelContext?) -> [Workout] {
        guard let context else { return [] }
        let descriptor = FetchDescriptor<Workout>(
            predicate: #Predicate<Workout> { $0.finishedAt != nil },
            sortBy: [SortDescriptor(\.startedAt)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    private func finishCardio() {
        guard ActivityStore.shared.runningCardio != nil else { return }
        ActivityStore.shared.finishCardio()
        Task { await ActivityQuestTracker.shared.refresh() }
    }

    /// Nach dem Schließen des Lift-Fensters: vorgemerkte Übung löschen.
    private func removePending() {
        guard let removed = pendingRemoval else { return }
        pendingRemoval = nil
        guard !removed.isDeleted else { return }
        withAnimation(.snappy) {
            workout.items.removeAll { $0 === removed }
            context.delete(removed)
            workout.renumber(workout.orderedItems)
        }
        try? context.save()
    }

    private func discard() {
        // Zuerst, damit der Dienst nie ein gelöschtes Training anfasst.
        TogetherService.shared.leave()
        finishCardio()
        RestTimerService.stop()
        context.delete(workout)
        try? context.save()
        TrainingSession.ended()
        Task { await CrewService.shared.publishLiveStatus() }
        coordinator.close()
    }
}

/// Comeback-Teil des Abschlusses (Variante D), nur wenn Muscle Memory gegriffen hat.
struct SummaryComeback {
    let subtotal: Int
    let multiplier: Int
    let levelBefore: Int
    let levelAfter: Int
    let bestLevel: Int
    /// Anteil des Rückwegs zur Bestmarke nach diesem Training (0…1).
    let progress: Double
    /// `nil`, wenn die Bestmarke wieder erreicht ist.
    let trainingsLeft: Int?

    var reachedBest: Bool { levelAfter >= bestLevel }
}

struct WorkoutSummary {
    let title: String
    let duration: TimeInterval
    let volume: Double
    let setCount: Int
    let lines: [XPLine]
    let xpGained: Int
    let levelBefore: Int
    let levelAfter: (level: Int, into: Int, needed: Int)
    let xpIntoBefore: Int
    let records: [String]
    let streak: Int
    let goalReachedNow: Bool
    let comeback: SummaryComeback?
    /// Mit diesem Training neu freigeschaltete Abzeichen (`BadgeCatalog.newlyUnlocked`). Wird kurz nach dem
    /// Einblenden gefüllt, deshalb `var`.
    var newBadges: [AwardBadge] = []

    static func make(workout: Workout, before: ProgressEngine, after: ProgressEngine) -> WorkoutSummary {
        let sets = workout.doneSetCount
        let goalNow = after.goalReached(inWeekOf: after.currentWeekStart) && !before.goalReached(inWeekOf: before.currentWeekStart)
        let entry = after.xp(for: workout)
        let lines = entry?.lines ?? []

        var comeback: SummaryComeback?
        if let entry, entry.multiplier > 1 {
            let status = after.comeback
            comeback = SummaryComeback(
                subtotal: entry.subtotal,
                multiplier: entry.multiplier,
                levelBefore: entry.levelBefore,
                levelAfter: entry.levelAfter,
                bestLevel: entry.bestLevel,
                progress: status?.progress ?? 1,
                trainingsLeft: status?.trainingsLeft
            )
        }

        var records: [String] = []
        for item in workout.orderedItems {
            for set in item.orderedSets where set.isRecord {
                records.append("\(Names.show(item.name)) · \(set.side.text)")
            }
        }

        let levelBefore = before.level
        return WorkoutSummary(
            title: Names.show(workout.title),
            duration: (workout.finishedAt ?? .now).timeIntervalSince(workout.startedAt),
            volume: workout.volume,
            setCount: sets,
            lines: lines,
            xpGained: entry?.total ?? 0,
            levelBefore: levelBefore.level,
            levelAfter: after.level,
            xpIntoBefore: levelBefore.into,
            records: records,
            streak: after.streakWeeks,
            goalReachedNow: goalNow,
            comeback: comeback
        )
    }
}
