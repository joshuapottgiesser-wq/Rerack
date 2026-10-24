import SwiftUI
import SwiftData

/// Hält den kompletten Ablauf eines laufenden Trainings zusammen:
/// Übersicht → Lift-Fenster → Abschluss.
struct WorkoutFlowView: View {
    @Bindable var workout: Workout

    @Environment(\.modelContext) private var context
    @Environment(WorkoutCoordinator.self) private var coordinator
    @Query(filter: #Predicate<Workout> { $0.finishedAt != nil }, sort: \Workout.startedAt)
    private var finished: [Workout]
    @AppStorage("weeklyGoal") private var weeklyGoal = 3

    @State private var path: [WorkoutExercise] = []
    @State private var summary: WorkoutSummary?

    var body: some View {
        ZStack {
            NavigationStack(path: $path) {
                WorkoutOverviewView(
                    workout: workout,
                    history: finished,
                    onOpen: { item in path = [item] },
                    onFinish: finish,
                    onDiscard: discard
                )
                .navigationDestination(for: WorkoutExercise.self) { item in
                    LiftView(workout: workout, startItem: item, history: finished, onFinish: finish)
                }
            }

            if let summary {
                WorkoutSummaryView(summary: summary) {
                    coordinator.close()
                }
                .transition(.move(edge: .bottom))
                .zIndex(1)
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.86), value: summary != nil)
    }

    private func finish() {
        guard workout.doneSetCount > 0 else {
            discard()
            return
        }
        let others = finished.filter { $0 !== workout }
        let before = ProgressEngine(workouts: others, weeklyGoal: weeklyGoal)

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

        let after = ProgressEngine(workouts: others + [workout], weeklyGoal: weeklyGoal)
        path = []
        summary = WorkoutSummary.make(workout: workout, before: before, after: after)
        Haptics.success()
    }

    private func discard() {
        RestTimerService.stop()
        context.delete(workout)
        try? context.save()
        coordinator.close()
    }
}

struct XPLine: Identifiable {
    let title: String
    let xp: Int
    var id: String { title }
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

    static func make(workout: Workout, before: ProgressEngine, after: ProgressEngine) -> WorkoutSummary {
        let sets = workout.doneSetCount
        let recordCount = max(0, after.recordDates.count - before.recordDates.count)
        let goalNow = after.goalReached(inWeekOf: after.currentWeekStart) && !before.goalReached(inWeekOf: before.currentWeekStart)

        var lines = [
            XPLine(title: L("\(sets) Sätze", "\(sets) sets"), xp: sets * XP.perSet),
            XPLine(title: L("Training abgeschlossen", "Workout finished"), xp: XP.perWorkout)
        ]
        if goalNow { lines.append(XPLine(title: L("Wochenziel erreicht", "Weekly goal reached"), xp: XP.weeklyGoal)) }
        if recordCount > 0 { lines.append(XPLine(title: recordCount == 1 ? L("Rekord-Bonus", "Record bonus") : L("\(recordCount) Rekorde", "\(recordCount) records"), xp: recordCount * XP.perRecord)) }

        var records: [String] = []
        for item in workout.orderedItems {
            for set in item.orderedSets where set.isRecord {
                records.append("\(Names.show(item.name)) · \(Fmt.kg(set.weight)) kg × \(set.reps)")
            }
        }

        let levelBefore = before.level
        return WorkoutSummary(
            title: Names.show(workout.title),
            duration: (workout.finishedAt ?? .now).timeIntervalSince(workout.startedAt),
            volume: workout.volume,
            setCount: sets,
            lines: lines,
            xpGained: max(0, after.totalXP - before.totalXP),
            levelBefore: levelBefore.level,
            levelAfter: after.level,
            xpIntoBefore: levelBefore.into,
            records: records,
            streak: after.streakWeeks,
            goalReachedNow: goalNow
        )
    }
}
