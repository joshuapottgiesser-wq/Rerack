//
//  Models.swift
//
//  Datenmodell (SwiftData). Aufbau eines Trainings:
//  Workout → WorkoutExercise (eine Übung im Training) → SetEntry (ein Satz).
//  Löschen ist kaskadierend: Wird ein Training gelöscht, verschwinden seine Übungen und Sätze mit.
//  `Exercise` ist die Übungsbibliothek, `WorkoutTemplate` eine gespeicherte Vorlage.
//  Übungen werden im Training per Name verknüpft, nicht per Beziehung.
//

import Foundation
import SwiftData

/// Eine Übung aus der Bibliothek (vorinstalliert oder selbst angelegt).
@Model
final class Exercise {
    var name: String
    var muscle: String
    var equipment: String
    var isCustom: Bool
    /// Herkunft, wenn die Übung bei einem Import angelegt wurde (z. B. "strong"). Sonst leer.
    var importSource: String? = nil

    init(name: String, muscle: String, equipment: String, isCustom: Bool = false) {
        self.name = name
        self.muscle = muscle
        self.equipment = equipment
        self.isCustom = isCustom
    }
}

/// Gespeicherte Vorlage, z. B. Push / Pull / Beine.
@Model
final class WorkoutTemplate {
    var name: String
    var exerciseNames: [String]
    var sortIndex: Int

    init(name: String, exerciseNames: [String], sortIndex: Int) {
        self.name = name
        self.exerciseNames = exerciseNames
        self.sortIndex = sortIndex
    }
}

/// Ein Training. Läuft, solange `finishedAt` leer ist.
@Model
final class Workout {
    var title: String
    var startedAt: Date
    var finishedAt: Date?
    var isDemo: Bool
    /// Herkunft, wenn das Training importiert wurde (z. B. "strong"). Sonst leer.
    /// Damit lässt sich ein Import später gesammelt entfernen.
    var importSource: String? = nil

    @Relationship(deleteRule: .cascade, inverse: \WorkoutExercise.workout)
    var items: [WorkoutExercise] = []

    init(title: String, startedAt: Date = .now, isDemo: Bool = false) {
        self.title = title
        self.startedAt = startedAt
        self.isDemo = isDemo
    }

    var orderedItems: [WorkoutExercise] {
        items.sorted { $0.order < $1.order }
    }

    var volume: Double {
        items.reduce(0) { $0 + $1.volume }
    }

    var doneSetCount: Int {
        items.reduce(0) { $0 + $1.doneSets.count }
    }

    /// Nächste Übung, die noch offene Sätze hat.
    var nextOpenItem: WorkoutExercise? {
        orderedItems.first { !$0.isComplete }
    }

    /// Reihenfolge nach Verschieben oder Löschen wieder durchnummerieren.
    func renumber(_ ordered: [WorkoutExercise]) {
        for (index, item) in ordered.enumerated() {
            item.order = index
        }
    }
}

/// Eine Übung innerhalb eines Trainings.
@Model
final class WorkoutExercise {
    var order: Int
    var name: String
    var muscle: String
    var workout: Workout?

    @Relationship(deleteRule: .cascade, inverse: \SetEntry.item)
    var sets: [SetEntry] = []

    init(order: Int, name: String, muscle: String) {
        self.order = order
        self.name = name
        self.muscle = muscle
    }

    var orderedSets: [SetEntry] {
        sets.sorted { $0.index < $1.index }
    }

    var doneSets: [SetEntry] {
        sets.filter { $0.done }
    }

    var isStarted: Bool {
        sets.contains { $0.done }
    }

    var isComplete: Bool {
        !sets.isEmpty && sets.allSatisfy { $0.done }
    }

    var volume: Double {
        doneSets.reduce(0) { $0 + $1.weight * Double($1.reps) }
    }
}

/// Ein einzelner Satz.
@Model
final class SetEntry {
    var index: Int
    var weight: Double
    var reps: Int
    var done: Bool
    // Wird beim Abhaken gesetzt und nach jeder Änderung am Verlauf von `RecordRecalculator` neu berechnet.
    var isRecord: Bool
    var completedAt: Date?
    var item: WorkoutExercise?

    init(index: Int, weight: Double, reps: Int, done: Bool = false, completedAt: Date? = nil) {
        self.index = index
        self.weight = weight
        self.reps = reps
        self.done = done
        self.isRecord = false
        self.completedAt = completedAt
    }

    /// Geschätztes Maximalgewicht (Epley-Formel).
    var e1RM: Double {
        weight * (1 + Double(reps) / 30)
    }
}

/// Sinnvolle Grenzen für Eingaben, damit Statistik und Rekorde nicht durch Tippfehler verfälscht werden.
enum InputLimits {
    static let maxWeight: Double = 1000
    static let maxReps = 200

    static func weight(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return min(max(value, 0), maxWeight)
    }

    static func reps(_ value: Int) -> Int {
        min(max(value, 1), maxReps)
    }
}
