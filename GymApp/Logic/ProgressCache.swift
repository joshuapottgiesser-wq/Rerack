//
//  ProgressCache.swift
//
//  Zwischenspeicher für die `ProgressEngine`. Dashboard, Statistik, Erfolge und Abschluss teilen
//  sich eine Berechnung, statt den ganzen Verlauf jeweils neu durchzurechnen.
//

import Foundation
import Observation
import SwiftData

/// Merkt sich die zuletzt berechnete `ProgressEngine`, damit Dashboard, Statistik und Erfolge
/// nicht jeweils alles neu rechnen. Vorher hat jeder Tab und jede Änderung am Zeitraum-Schalter
/// den kompletten Verlauf neu durchgerechnet.
///
/// Neu gerechnet wird, wenn sich die Liste der abgeschlossenen Trainings, das Wochenziel oder der Tag
/// ändert, oder wenn `invalidate()` aufgerufen wird (nach dem Bearbeiten eines vergangenen Trainings).
/// Bewusst nicht bei jedem Speichern: Das Lift-Fenster speichert nach jedem Satz, und dann würde
/// während des Trainings im Hintergrund ständig alles neu gerechnet.
/// Wer abgeschlossene Trainings inhaltlich ändert, ohne dass sich die Liste ändert, muss `invalidate()` aufrufen.
@MainActor
@Observable
final class ProgressCache {
    static let shared = ProgressCache()

    /// Wird bei `invalidate()` hochgezählt. Ansichten, die die Engine lesen, hängen davon ab
    /// und zeichnen sich danach neu.
    private(set) var version = 0

    @ObservationIgnored private var cached: ProgressEngine?
    @ObservationIgnored private var cachedKey: Key?
    @ObservationIgnored private var prefetched = false

    // Woran der Zwischenspeicher erkennt, dass neu gerechnet werden muss. `ids` sind die Speicheradressen
    // der Trainings-Objekte. Sie bleiben stabil, weil die zwischengespeicherte Engine die Objekte festhält.
    private struct Key: Equatable {
        let ids: Set<ObjectIdentifier>
        let weeklyGoal: Int
        let day: Date
        let version: Int
    }

    private init() {}

    /// Die Engine für diese Trainingsliste, aus dem Zwischenspeicher, wenn sich nichts geändert hat.
    func engine(workouts: [Workout], weeklyGoal: Int) -> ProgressEngine {
        // Nur abgeschlossene Trainings zählen, egal ob die Ansicht ein laufendes mitliefert.
        let finished = workouts.filter { $0.finishedAt != nil }
        let key = Key(
            ids: Set(finished.map(ObjectIdentifier.init)),
            weeklyGoal: weeklyGoal,
            day: Calendar.current.startOfDay(for: .now),
            version: version
        )
        if let cached, cachedKey == key {
            return cached
        }
        if !prefetched, let context = finished.first?.modelContext {
            prefetch(context)
        }
        let engine = ProgressEngine(workouts: finished, weeklyGoal: weeklyGoal)
        cached = engine
        cachedKey = key
        return engine
    }

    /// Versuch (26.10.2026): Übungen und Sätze in zwei großen Abfragen vorladen, statt dass SwiftData
    /// sie Training für Training einzeln nachlädt. Joshi hat 489 ms fürs Lesen von 336 Trainings gemessen.
    /// Ob das hilft, zeigt die Debug-Ausgabe („Vorladen“ und „Daten lesen“). Bringt es nichts, wieder entfernen.
    private func prefetch(_ context: ModelContext) {
        prefetched = true
        ProgressEngine.measure("Vorladen") {
            var items = FetchDescriptor<WorkoutExercise>()
            items.relationshipKeyPathsForPrefetching = [\.sets]
            _ = try? context.fetch(items)
            var workouts = FetchDescriptor<Workout>(predicate: #Predicate<Workout> { $0.finishedAt != nil })
            workouts.relationshipKeyPathsForPrefetching = [\.items]
            _ = try? context.fetch(workouts)
        }
    }

    /// Zwischenspeicher sofort verwerfen, z. B. direkt nach dem Abschluss eines Trainings.
    func invalidate() {
        cached = nil
        cachedKey = nil
        version += 1
    }
}
