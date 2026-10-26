//
//  AppDatabase.swift
//
//  Lädt die SwiftData-Datenbank mit Versionsnummer und Migrationsplan (S1 aus dem Code-Review).
//  Schlägt das Laden fehl, zeigt die App `DatabaseErrorView` statt abzustürzen. Die Daten auf dem
//  iPhone werden dabei nicht angefasst, ein späteres Update mit passender Migration kann sie wieder öffnen.
//
//  So wird das Datenmodell künftig geändert (wichtig, sonst können Nutzerdaten verloren gehen):
//  1. Die heutigen Modellklassen als Kopie in `SchemaV1` einfrieren (verschachtelte Klassen).
//  2. `SchemaV2` anlegen, das die geänderten Klassen aus `Models.swift` auflistet.
//  3. In `GymMigrationPlan` `SchemaV2` ergänzen und eine `MigrationStage` von V1 nach V2 eintragen
//     (`.lightweight` für neue optionale Felder, `.custom` wenn Daten umgerechnet werden müssen).
//  4. `AppDatabase.load` auf das neueste Schema umstellen.
//

import Foundation
import SwiftData

/// Version 1.0.0 = Stand vom 26.10.2026, inklusive `importSource` an `Workout` und `Exercise`.
enum SchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] {
        [Exercise.self, WorkoutTemplate.self, Workout.self, WorkoutExercise.self, SetEntry.self]
    }
}

/// Alle bisherigen Versionen der Datenbank, älteste zuerst, und wie man von einer zur nächsten kommt.
enum GymMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [SchemaV1.self]
    }

    /// Noch keine Schritte, weil es erst eine Version gibt.
    static var stages: [MigrationStage] {
        []
    }
}

enum AppDatabase {
    /// Öffnet die Datenbank. Gibt den Fehler zurück, statt die App abstürzen zu lassen.
    static func load() -> Result<ModelContainer, Error> {
        do {
            let schema = Schema(versionedSchema: SchemaV1.self)
            let container = try ModelContainer(
                for: schema,
                migrationPlan: GymMigrationPlan.self,
                configurations: ModelConfiguration(schema: schema)
            )
            return .success(container)
        } catch {
            return .failure(error)
        }
    }
}
