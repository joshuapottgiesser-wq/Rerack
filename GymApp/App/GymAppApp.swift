//
//  GymAppApp.swift
//
//  Einstiegspunkt der App. Legt die SwiftData-Datenbank mit allen fünf Datentypen an,
//  füllt sie beim allerersten Start mit Übungen, Vorlagen und Beispiel-Trainings (`SeedData`)
//  und zeigt danach `RootView`.
//

import SwiftUI
import SwiftData

@main
struct GymAppApp: App {
    let container: ModelContainer = {
        let schema = Schema([
            Exercise.self,
            WorkoutTemplate.self,
            Workout.self,
            WorkoutExercise.self,
            SetEntry.self
        ])
        do {
            return try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema))
        } catch {
            // Review 26.10.2026: Scheitert das Laden (z. B. nach einer Schema-Änderung, die SwiftData nicht
            // selbst migrieren kann), stürzt die App bei jedem Start ab. Vor dem Test mit Freunden ersetzen:
            // VersionedSchema + Migrationsplan und ein Fehlerbildschirm statt fatalError.
            fatalError("Datenbank konnte nicht geladen werden: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
                .onAppear {
                    SeedData.seedIfNeeded(container.mainContext)
                }
        }
        .modelContainer(container)
    }
}
