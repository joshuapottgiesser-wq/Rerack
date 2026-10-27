//
//  TestScenarios.swift
//
//  Testszenarien für Debug-Builds: ersetzen die Beispiel-Trainings durch einen bestimmten Verlauf,
//  z. B. eine lange Pause, damit sich Comeback und Deckel ausprobieren lassen.
//

import Foundation
import SwiftData

// Nur in Debug-Builds: Die Szenarien braucht ausschließlich `TestScenariosView`, die selbst nur in
// Debug-Builds existiert. So landet der Testcode nicht in TestFlight- oder App-Store-Builds.
#if DEBUG

/// Umschaltbare Beispieldaten zum Ausprobieren von XP, Streak und Comeback.
/// Ersetzen nur Beispiel-Trainings (`isDemo`), eigene Trainings bleiben unberührt.
/// Die Zahlen in den Beschreibungen gelten für Wochenziel 3.
enum TestScenario: String, CaseIterable, Identifiable {
    case onTrack
    case goalDone
    case comebackPaused
    case comebackRunning
    case veteranPause
    case empty

    var id: String { rawValue }

    var title: String {
        switch self {
        case .onTrack: return L("Läuft gut", "On track")
        case .goalDone: return L("Wochenziel geschafft", "Weekly goal done")
        case .comebackPaused: return L("Comeback: 6 Wochen Pause", "Comeback: 6-week break")
        case .comebackRunning: return L("Comeback läuft", "Comeback in progress")
        case .veteranPause: return L("Veteran mit langer Pause", "Veteran after a long break")
        case .empty: return L("Neustart ohne Daten", "Fresh start, no data")
        }
    }

    var detail: String {
        switch self {
        case .onTrack:
            return L("12 Wochen regelmäßig, diese Woche bis zu 2 von 3 Trainings. Zeigt Wochenkarte, Streak und Quests.",
                     "12 regular weeks, up to 2 of 3 workouts this week. Shows week card, streak and quests.")
        case .goalDone:
            return L("Wie „Läuft gut“, aber das Wochenziel ist schon erreicht.",
                     "Like “On track”, but the weekly goal is already reached.")
        case .comebackPaused:
            return L("16 Wochen Training, danach 6 Wochen Pause. Zeigt das Comeback-Dashboard. Ein Training danach zeigt den Abschluss mit Muscle Memory ×2.",
                     "16 weeks of training, then a 6-week break. Shows the comeback dashboard. One workout afterwards shows the summary with muscle memory ×2.")
        case .comebackRunning:
            return L("Wie die Pause, aber mit 2 Trainings seit der Rückkehr. Zeigt den Fortschritt auf dem Rückweg.",
                     "Like the break, but with 2 workouts since coming back. Shows progress on the way back.")
        case .veteranPause:
            return L("Rund 1,6 Jahre Training (Level um 25), dann 8 Wochen Pause. Testet den 8-Wochen-Deckel. Das Anlegen dauert ein paar Sekunden.",
                     "About 1.6 years of training (level around 25), then an 8-week break. Tests the 8-week cap. Takes a few seconds to create.")
        case .empty:
            return L("Löscht alle Beispiel-Trainings. Zeigt die leeren Zustände wie bei einer neuen Installation.",
                     "Deletes all sample workouts. Shows the empty states like a fresh install.")
        }
    }
}

enum ScenarioBuilder {
    /// Gleicher Kalender wie in `ProgressEngine` (Woche beginnt Montag).
    private static var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        cal.minimumDaysInFirstWeek = 4
        cal.locale = Locale(identifier: "de_DE")
        return cal
    }

    /// Ersetzt alle Beispiel-Trainings durch das gewählte Szenario.
    @MainActor
    static func apply(_ scenario: TestScenario, context: ModelContext, now: Date = .now) {
        let demo = (try? context.fetch(FetchDescriptor<Workout>(predicate: #Predicate<Workout> { $0.isDemo }))) ?? []
        demo.forEach { context.delete($0) }

        let cal = calendar
        let today = cal.startOfDay(for: now)
        func daysAgo(_ n: Int) -> Date { cal.date(byAdding: .day, value: -n, to: today) ?? today }

        var days: [Date] = []
        switch scenario {
        case .onTrack, .goalDone:
            let weekStart = cal.dateInterval(of: .weekOfYear, for: now)?.start ?? today
            let historyStart = cal.date(byAdding: .weekOfYear, value: -12, to: weekStart) ?? weekStart
            let lastDayBefore = cal.date(byAdding: .day, value: -1, to: weekStart) ?? weekStart
            days = trainingDays(from: historyStart, through: lastDayBefore)
            days += thisWeekDays(count: scenario == .goalDone ? 3 : 2, weekStart: weekStart, today: today, now: now)
        case .comebackPaused:
            days = trainingDays(from: daysAgo(43 + 16 * 7), through: daysAgo(43))
        case .comebackRunning:
            days = trainingDays(from: daysAgo(50 + 16 * 7), through: daysAgo(50))
            days += [daysAgo(5), daysAgo(2)]
        case .veteranPause:
            days = trainingDays(from: daysAgo(57 + 85 * 7), through: daysAgo(57))
        case .empty:
            days = []
        }

        insertWorkouts(on: days, context: context, now: now)
        try? context.save()

        let finished = (try? context.fetch(FetchDescriptor<Workout>(predicate: #Predicate<Workout> { $0.finishedAt != nil }))) ?? []
        RecordRecalculator.recompute(finished)
        try? context.save()
    }

    /// Montag, Mittwoch, Freitag im Zeitraum.
    private static func trainingDays(from start: Date, through end: Date) -> [Date] {
        let cal = calendar
        var result: [Date] = []
        var day = cal.startOfDay(for: start)
        let last = cal.startOfDay(for: end)
        while day <= last {
            let index = (cal.component(.weekday, from: day) + 5) % 7 // 0 = Montag
            if [0, 2, 4].contains(index) { result.append(day) }
            guard let next = cal.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return result
    }

    /// Bis zu `count` Trainingstage in der laufenden Woche, nie in der Zukunft.
    private static func thisWeekDays(count: Int, weekStart: Date, today: Date, now: Date) -> [Date] {
        let cal = calendar
        var earlier: [Date] = []
        var day = weekStart
        while day < today {
            earlier.append(day)
            guard let next = cal.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        // Lieber verteilte Tage als direkt aufeinanderfolgende.
        var picked = Array(earlier.enumerated().filter { $0.offset % 2 == 0 }.map(\.element).suffix(count))
        if picked.count < count {
            picked = Array(earlier.suffix(count))
        }
        // Reicht die Woche noch nicht, zählt heute mit, sofern schon Zeit vergangen ist.
        if picked.count < count, now.timeIntervalSince(today) > 3 * 3600 {
            picked.append(today)
        }
        return picked
    }

    @MainActor
    private static func insertWorkouts(on days: [Date], context: ModelContext, now: Date) {
        let rotation = ["Ganzkörper A", "Ganzkörper B", "Oberkörper", "Unterkörper"]
        for (index, day) in days.enumerated() {
            // Abends um 18 Uhr, heute höchstens vor 2 Stunden.
            var start = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: day) ?? day
            if start > now.addingTimeInterval(-2 * 3600) {
                start = now.addingTimeInterval(-2 * 3600)
            }
            let name = rotation[index % rotation.count]
            guard let template = SeedData.templates.first(where: { $0.name == name }) else { continue }

            // Langsam abflachender Kraftzuwachs, auch über lange Zeiträume realistisch.
            let weeks = Double(index) / 3
            let factor = 1 + 0.35 * (1 - exp(-weeks / 30))

            let workout = Workout(title: name, startedAt: start, isDemo: true)
            context.insert(workout)
            for (order, exerciseName) in template.exercises.enumerated() {
                let item = WorkoutExercise(order: order, name: exerciseName, muscle: SeedData.muscle(for: exerciseName))
                workout.items.append(item)
                let base = SeedData.startWeight(for: exerciseName)
                let weight = SeedData.roundToPlate(base * factor)
                for (setIndex, reps) in [8, 8, 6].enumerated() {
                    item.sets.append(SetEntry(
                        index: setIndex,
                        weight: weight,
                        reps: reps,
                        done: true,
                        completedAt: start.addingTimeInterval(Double(order * 600 + setIndex * 150))
                    ))
                }
            }
            workout.finishedAt = start.addingTimeInterval(52 * 60)
        }
    }
}

#endif
