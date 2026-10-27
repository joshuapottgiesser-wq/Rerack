//
//  SeedData.swift
//
//  Startdaten: Übungsbibliothek, Muskelgruppen und Vorlagen. Beispiel-Trainings gibt es seit dem
//  27.10.2026 nicht mehr. Dazu `WorkoutBuilder`, der neue Übungen mit den Werten vom letzten Mal vorbelegt.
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
        // Keine Beispiel-Trainings mehr (Joshi, 27.10.2026): Sie zählten überall wie echte Trainings
        // (XP, Level, Abzeichen, Rekorde, vorbelegte Gewichte). Ein neuer Nutzer startet jetzt bei null.
        // Zum Ausprobieren mit Verlauf gibt es in Debug-Builds die Testszenarien.
        try? context.save()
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
