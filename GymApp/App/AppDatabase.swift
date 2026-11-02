//
//  AppDatabase.swift
//
//  Lädt die SwiftData-Datenbank mit Versionsnummer und Migrationsplan (S1 aus dem Code-Review).
//  Schlägt das Laden fehl, zeigt die App `DatabaseErrorView` statt abzustürzen. Die Daten auf dem
//  iPhone werden dabei nicht angefasst, ein späteres Update mit passender Migration kann sie wieder öffnen.
//
//  So wird das Datenmodell künftig geändert (wichtig, sonst können Nutzerdaten verloren gehen):
//  1. Die heutigen Modellklassen als Kopie im neuesten Schema einfrieren (verschachtelte Klassen,
//     so wie unten in `SchemaV1`).
//  2. Ein neues Schema anlegen, das die geänderten Klassen aus `Models.swift` auflistet.
//  3. In `GymMigrationPlan` das neue Schema ergänzen und eine `MigrationStage` eintragen
//     (`.lightweight` für neue optionale Felder, `.custom` wenn Daten umgerechnet werden müssen).
//  4. `AppDatabase.current` auf das neueste Schema umstellen.
//
//  Verlauf:
//  - V1 (26.10.2026): erste Version mit Versionsnummer, inklusive `importSource`.
//  - V2 (28.10.2026): `SetEntry.rightWeight` und `SetEntry.rightReps` für Übungen mit getrennten Seiten.
//    Nur neue optionale Felder, deshalb eine leichte Migration: bestehende Sätze bekommen `nil`.
//

import Foundation
import SwiftData

/// Version 1.0.0 = Stand vom 26.10.2026 bis 28.10.2026. Eingefrorene Kopie der damaligen Modelle.
/// **Nicht mehr ändern.** Jede Abweichung (Feld, Standardwert, Beziehung) passt nicht mehr zu den
/// Datenbanken auf den iPhones, dann kann die App sie nicht öffnen.
enum SchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] {
        [Exercise.self, WorkoutTemplate.self, Workout.self, WorkoutExercise.self, SetEntry.self]
    }

    @Model
    final class Exercise {
        var name: String
        var muscle: String
        var equipment: String
        var isCustom: Bool
        var importSource: String? = nil

        init(name: String, muscle: String, equipment: String, isCustom: Bool = false) {
            self.name = name
            self.muscle = muscle
            self.equipment = equipment
            self.isCustom = isCustom
        }
    }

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

    @Model
    final class Workout {
        var title: String
        var startedAt: Date
        var finishedAt: Date?
        var isDemo: Bool
        var importSource: String? = nil

        @Relationship(deleteRule: .cascade, inverse: \SchemaV1.WorkoutExercise.workout)
        var items: [SchemaV1.WorkoutExercise] = []

        init(title: String, startedAt: Date = .now, isDemo: Bool = false) {
            self.title = title
            self.startedAt = startedAt
            self.isDemo = isDemo
        }
    }

    @Model
    final class WorkoutExercise {
        var order: Int
        var name: String
        var muscle: String
        var workout: SchemaV1.Workout?

        @Relationship(deleteRule: .cascade, inverse: \SchemaV1.SetEntry.item)
        var sets: [SchemaV1.SetEntry] = []

        init(order: Int, name: String, muscle: String) {
            self.order = order
            self.name = name
            self.muscle = muscle
        }
    }

    @Model
    final class SetEntry {
        var index: Int
        var weight: Double
        var reps: Int
        var done: Bool
        var isRecord: Bool
        var completedAt: Date?
        var item: SchemaV1.WorkoutExercise?

        init(index: Int, weight: Double, reps: Int, done: Bool = false, completedAt: Date? = nil) {
            self.index = index
            self.weight = weight
            self.reps = reps
            self.done = done
            self.isRecord = false
            self.completedAt = completedAt
        }
    }
}

/// Version 2.0.0 = ab 28.10.2026. Die aktuellen Modelle aus `Models.swift`.
enum SchemaV2: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)

    static var models: [any PersistentModel.Type] {
        [Exercise.self, WorkoutTemplate.self, Workout.self, WorkoutExercise.self, SetEntry.self]
    }
}

/// Alle bisherigen Versionen der Datenbank, älteste zuerst, und wie man von einer zur nächsten kommt.
enum GymMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [SchemaV1.self, SchemaV2.self]
    }

    static var stages: [MigrationStage] {
        [v1ToV2]
    }

    /// Nur zwei neue optionale Felder an `SetEntry`. Bestehende Sätze bekommen `nil` (= beide Seiten zusammen).
    static let v1ToV2 = MigrationStage.lightweight(fromVersion: SchemaV1.self, toVersion: SchemaV2.self)
}

enum AppDatabase {
    /// Das neueste Schema. Neue Datenbanken werden direkt so angelegt.
    static let current: any VersionedSchema.Type = SchemaV2.self

    /// Öffnet die Datenbank. Gibt den Fehler zurück, statt die App abstürzen zu lassen.
    static func load() -> Result<ModelContainer, Error> {
        do {
            let schema = Schema(versionedSchema: current)
            let container = try ModelContainer(
                for: schema,
                migrationPlan: GymMigrationPlan.self,
                // Ausdrücklich ohne iCloud. Standard ist `.automatic`: Sobald die App CloudKit nutzt (Crews), würde
                // SwiftData sonst den ganzen Verlauf synchronisieren wollen und das Öffnen scheitert an den
                // Modellen. Trainings bleiben auf dem iPhone (Fair & privat). Fehler von Joshi, 02.11.2026.
                configurations: ModelConfiguration(schema: schema, cloudKitDatabase: .none)
            )
            return .success(container)
        } catch {
            return .failure(error)
        }
    }
}
