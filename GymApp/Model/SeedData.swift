//
//  SeedData.swift
//
//  Startdaten: Übungsbibliothek, Muskelgruppen, Vorlagen und Beispiel-Trainings der letzten
//  zehn Wochen. Dazu `WorkoutBuilder`, der neue Übungen mit den Werten vom letzten Mal vorbelegt.
//

import Foundation
import SwiftData

enum SeedData {
    /// Übungsbibliothek: Name, Muskelgruppe, Gerät, Startgewicht in kg.
    static let library: [(name: String, muscle: String, equipment: String, startWeight: Double)] = [
        ("Bankdrücken", "Brust", "Langhantel", 60),
        ("Schrägbankdrücken", "Brust", "Kurzhantel", 22.5),
        ("Butterfly", "Brust", "Maschine", 40),
        ("Dips", "Brust", "Körpergewicht", 0),
        ("Klimmzüge", "Rücken", "Körpergewicht", 0),
        ("Langhantelrudern", "Rücken", "Langhantel", 50),
        ("Latzug", "Rücken", "Kabelzug", 50),
        ("Face Pulls", "Schultern", "Kabelzug", 20),
        ("Kniebeuge", "Beine", "Langhantel", 70),
        ("Beinpresse", "Beine", "Maschine", 120),
        ("Rumänisches Kreuzheben", "Beine", "Langhantel", 70),
        ("Kreuzheben", "Rücken", "Langhantel", 90),
        ("Wadenheben", "Beine", "Maschine", 60),
        ("Schulterdrücken", "Schultern", "Kurzhantel", 18),
        ("Seitheben", "Schultern", "Kurzhantel", 8),
        ("Bizepscurls", "Arme", "Kurzhantel", 12),
        ("Trizepsdrücken", "Arme", "Kabelzug", 25),
        ("Plank", "Rumpf", "Körpergewicht", 0)
    ]

    static let muscles = ["Brust", "Rücken", "Beine", "Schultern", "Arme", "Rumpf"]

    static let templates: [(name: String, exercises: [String])] = [
        ("Push", ["Schulterdrücken", "Bankdrücken", "Schrägbankdrücken", "Seitheben", "Trizepsdrücken"]),
        ("Pull", ["Klimmzüge", "Langhantelrudern", "Latzug", "Face Pulls", "Bizepscurls"]),
        ("Beine", ["Kniebeuge", "Rumänisches Kreuzheben", "Beinpresse", "Wadenheben"])
    ]

    static func startWeight(for name: String) -> Double {
        library.first { $0.name == name }?.startWeight ?? 20
    }

    static func muscle(for name: String) -> String {
        library.first { $0.name == name }?.muscle ?? "Sonstiges"
    }

    @MainActor
    static func seedIfNeeded(_ context: ModelContext) {
        let count = (try? context.fetchCount(FetchDescriptor<Exercise>())) ?? 0
        guard count == 0 else { return }

        for entry in library {
            context.insert(Exercise(name: entry.name, muscle: entry.muscle, equipment: entry.equipment))
        }
        for (index, template) in templates.enumerated() {
            context.insert(WorkoutTemplate(name: template.name, exerciseNames: template.exercises, sortIndex: index))
        }
        seedDemoHistory(context)
        try? context.save()
    }

    /// Beispiel-Trainings der letzten 10 Wochen, damit Dashboard und Statistik direkt etwas zeigen.
    /// Lassen sich unter „Erfolge“ mit einem Tap löschen.
    @MainActor
    static func seedDemoHistory(_ context: ModelContext) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        guard let thisWeek = calendar.dateInterval(of: .weekOfYear, for: .now)?.start else { return }

        let rotation = ["Push", "Pull", "Beine"]
        var sessionIndex = 0

        for weeksAgo in stride(from: 10, through: 0, by: -1) {
            if weeksAgo == 6 { continue } // eine Woche Pause, wie im echten Leben
            guard let weekStart = calendar.date(byAdding: .weekOfYear, value: -weeksAgo, to: thisWeek) else { continue }
            let progress = Double(10 - weeksAgo)

            for dayOffset in [0, 2, 4] {
                guard let day = calendar.date(byAdding: .day, value: dayOffset, to: weekStart),
                      let start = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: day),
                      start < Date.now.addingTimeInterval(-3600) else { continue }

                let name = rotation[sessionIndex % rotation.count]
                sessionIndex += 1
                guard let template = templates.first(where: { $0.name == name }) else { continue }

                let workout = Workout(title: name, startedAt: start, isDemo: true)
                context.insert(workout)

                for (order, exerciseName) in template.exercises.enumerated() {
                    let item = WorkoutExercise(order: order, name: exerciseName, muscle: muscle(for: exerciseName))
                    workout.items.append(item)
                    let base = startWeight(for: exerciseName)
                    let weight = roundToPlate(base * (1 + 0.025 * progress))
                    let repsPlan = [8, 8, 6]
                    for (setIndex, reps) in repsPlan.enumerated() {
                        let set = SetEntry(
                            index: setIndex,
                            weight: weight,
                            reps: reps,
                            done: true,
                            completedAt: start.addingTimeInterval(Double(order * 600 + setIndex * 150))
                        )
                        item.sets.append(set)
                    }
                }
                workout.finishedAt = start.addingTimeInterval(52 * 60)
            }
        }
    }

    static func roundToPlate(_ value: Double) -> Double {
        (value / 2.5).rounded() * 2.5
    }
}

/// Baut neue Übungen mit sinnvollen Startwerten (Werte vom letzten Mal).
enum WorkoutBuilder {
    static func makeItem(order: Int, name: String, muscle: String, history: [Workout]) -> WorkoutExercise {
        let item = WorkoutExercise(order: order, name: name, muscle: muscle)
        let previous = lastSets(for: name, history: history)
        if previous.isEmpty {
            let weight = SeedData.startWeight(for: name)
            for index in 0..<3 {
                item.sets.append(SetEntry(index: index, weight: weight, reps: 8))
            }
        } else {
            for (index, old) in previous.enumerated() {
                item.sets.append(SetEntry(index: index, weight: old.weight, reps: old.reps))
            }
        }
        return item
    }

    /// Erledigte Sätze dieser Übung aus dem letzten Training, in dem sie vorkam.
    static func lastSets(for name: String, history: [Workout]) -> [SetEntry] {
        let finished = history
            .filter { $0.finishedAt != nil }
            .sorted { $0.startedAt > $1.startedAt }
        for workout in finished {
            if let item = workout.items.first(where: { $0.name == name }) {
                let sets = item.orderedSets.filter { $0.done }
                if !sets.isEmpty { return sets }
            }
        }
        return []
    }
}
