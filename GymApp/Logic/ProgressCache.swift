//
//  ProgressCache.swift
//
//  Zwischenspeicher für die `ProgressEngine`. Dashboard, Statistik, Erfolge und Abschluss teilen
//  sich eine Berechnung, statt den ganzen Verlauf jeweils neu durchzurechnen.
//  Zusätzlich merkt er sich die Kopie jedes abgeschlossenen Trainings (`WorkoutSnapshot`). Das Lesen
//  aus der Datenbank war der teure Teil (489 von 508 ms bei 336 Trainings). Nach einem neuen Training
//  wird deshalb nur dieses eine Training gelesen, nicht wieder der ganze Verlauf.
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
    /// Kopien abgeschlossener Trainings, nach Datenbank-ID. Abgeschlossene Trainings ändern sich nur
    /// beim Bearbeiten, danach leert `invalidate()` diesen Speicher.
    @ObservationIgnored private var snapshots: [PersistentIdentifier: WorkoutSnapshot] = [:]
    /// Rekordliste der früheren Trainings für das laufende Training (Lift-Fenster). Liegt hier statt im
    /// Lift-Fenster, damit sie Minimieren und Zurückholen übersteht. Vorher wurde sie bei jedem Öffnen
    /// des Lift-Fensters aus dem ganzen Verlauf neu gelesen, das hakte beim Hineinwechseln.
    @ObservationIgnored private var liftHistoryCache: (owner: Workout, cache: HistoryBookCache)?
    /// Pro Übung die erledigten Sätze aus dem letzten Training, in dem sie vorkam (29.10.2026).
    /// Vorher sortierte die Übungssuche bei jedem Antippen den ganzen Verlauf und lud Training für Training
    /// die Übungen nach, bis sie fündig wurde, bei seltenen Übungen alle 336. Jetzt einmal aus den Kopien.
    @ObservationIgnored private var lastSetsIndex: [String: [SetSides]]?
    /// Pro Übung die erledigten Sätze der letzten zwei Einheiten, neueste zuerst. Für den Coach (01.11.2026).
    @ObservationIgnored private var recentSetsIndex: [String: [CoachSession]]?
    /// Pro Übung das geschätzte Maximum für die Übungsauswahl (02.11.2026).
    @ObservationIgnored private var maxIndex: [String: EstimatedMax]?
    @ObservationIgnored private var kiloCache: KiloClub?

    // Woran der Zwischenspeicher erkennt, dass neu gerechnet werden muss. `ids` sind die Speicheradressen
    // der Trainings-Objekte. Sie bleiben stabil, weil die zwischengespeicherte Engine die Objekte festhält.
    private struct Key: Equatable {
        let ids: Set<ObjectIdentifier>
        let weeklyGoal: Int
        let day: Date
        let version: Int
        /// Stand der gespeicherten Quests außerhalb des Gyms (Cardio, Schritte).
        let activityVersion: Int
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
            version: version,
            // Liest `ActivityStore.version` mit, damit Ansichten nach einer erledigten Cardio-
            // oder Schritte-Quest neu zeichnen. Die Kopien der Trainings bleiben dabei erhalten.
            activityVersion: ActivityStore.shared.version
        )
        if let cached, cachedKey == key {
            return cached
        }
        if !prefetched, let context = finished.first?.modelContext {
            prefetch(context)
        }
        // Kopien vorab holen (neue Trainings werden dabei einmal gelesen). Die Engine bekommt danach
        // nur eine einfache Nachschlage-Tabelle, die nichts mehr aus der Datenbank liest.
        let table: [ObjectIdentifier: WorkoutSnapshot] = ProgressEngine.measure("Kopien holen") {
            var result: [ObjectIdentifier: WorkoutSnapshot] = [:]
            for workout in finished {
                result[ObjectIdentifier(workout)] = snapshot(of: workout)
            }
            return result
        }
        let engine = ProgressEngine(workouts: finished, completions: ActivityStore.shared.completions,
                                    weeklyGoal: weeklyGoal) { workout in
            table[ObjectIdentifier(workout)] ?? WorkoutSnapshot(workout)
        }
        cached = engine
        cachedKey = key
        lastSetsIndex = nil
        recentSetsIndex = nil
        maxIndex = nil
        kiloCache = nil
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

    /// Kopie eines abgeschlossenen Trainings: aus dem Speicher, sonst einmal aus der Datenbank lesen.
    private func snapshot(of workout: Workout) -> WorkoutSnapshot {
        let key = workout.persistentModelID
        if var known = snapshots[key] {
            // Die Kopie gehört zum selben Training, das Objekt kann aber neu geladen worden sein.
            known.id = ObjectIdentifier(workout)
            return known
        }
        let fresh = WorkoutSnapshot(workout)
        snapshots[key] = fresh
        return fresh
    }

    /// Erledigte Sätze einer Übung aus dem letzten abgeschlossenen Training, in dem sie vorkam.
    /// Leere Liste = Übung noch nie gemacht. `nil` = gerade keine Berechnung im Speicher (dann muss der
    /// Aufrufer selbst im Verlauf suchen). Das Verzeichnis wird beim ersten Aufruf einmal aus den Kopien gebaut.
    func lastSides(for name: String) -> [SetSides]? {
        guard let engine = cached else { return nil }
        if lastSetsIndex == nil {
            var index: [String: [SetSides]] = [:]
            for workout in engine.snapshots.sorted(by: { $0.startedAt > $1.startedAt }) {
                for item in workout.items where index[item.name] == nil && !item.doneSets.isEmpty {
                    index[item.name] = item.doneSets.map(\.side)
                }
            }
            lastSetsIndex = index
        }
        return lastSetsIndex?[name] ?? []
    }

    /// Frühere Einheiten einer Übung mit Datum, neueste zuerst, höchstens `coachSessions` (für den Coach).
    /// `nil` = gerade keine Berechnung im Speicher, leer = Übung noch nie gemacht.
    func recentSessions(for name: String) -> [CoachSession]? {
        guard let engine = cached else { return nil }
        if recentSetsIndex == nil {
            var index: [String: [CoachSession]] = [:]
            for workout in engine.snapshots.sorted(by: { $0.startedAt > $1.startedAt }) {
                for item in workout.items where !item.doneSets.isEmpty && (index[item.name]?.count ?? 0) < Self.coachSessions {
                    index[item.name, default: []].append(CoachSession(date: workout.startedAt, sets: item.doneSets.map(\.side)))
                }
            }
            recentSetsIndex = index
        }
        return recentSetsIndex?[name] ?? []
    }

    /// So viele frühere Einheiten pro Übung bekommt der Coach. Reicht für 3 Wochen Plateau bei 4 Einheiten pro Woche.
    static let coachSessions = 12

    /// Geschätztes Maximum (1RM) einer Übung für die Übungsauswahl: bestes e1RM der letzten 12 Wochen,
    /// sonst das beste überhaupt (dann `recent == false`). Wie beim Kilo-Club zählen nur Sätze mit Gewicht und
    /// höchstens 10 Wiederholungen, weil die Epley-Formel darüber zu hoch schätzt. `nil` = keine passenden Sätze.
    func estimatedMax(for name: String, engine: ProgressEngine) -> EstimatedMax? {
        if maxIndex == nil {
            let cutoff = Calendar.current.date(byAdding: .weekOfYear, value: -EstimatedMax.recentWeeks, to: .now) ?? .distantPast
            var recent: [String: Double] = [:]
            var allTime: [String: Double] = [:]
            for workout in engine.snapshots {
                for item in workout.items {
                    for set in item.doneSets {
                        let standard = set.side.standard
                        guard standard.weight > 0, standard.reps <= 10 else { continue }
                        let value = SetSides.e1RM(standard)
                        allTime[item.name] = max(allTime[item.name] ?? 0, value)
                        if workout.startedAt >= cutoff {
                            recent[item.name] = max(recent[item.name] ?? 0, value)
                        }
                    }
                }
            }
            var index: [String: EstimatedMax] = [:]
            for (exercise, best) in allTime {
                if let value = recent[exercise] {
                    index[exercise] = EstimatedMax(value: value, recent: true)
                } else {
                    index[exercise] = EstimatedMax(value: best, recent: false)
                }
            }
            maxIndex = index
        }
        return maxIndex?[name]
    }

    /// Kilo-Club für den Heute-Screen: bestes e1RM aus Kniebeuge, Bankdrücken und Kreuzheben,
    /// gerechnet wie im Abzeichen (`BadgeMetrics`, nur Sätze bis 10 Wdh.).
    func kiloClub(engine: ProgressEngine) -> KiloClub {
        if let kiloCache { return kiloCache }
        var best: [String: Double] = [:]
        for workout in engine.snapshots {
            for item in workout.items where BadgeMetrics.kiloLifts.contains(item.name) {
                for set in item.doneSets where (1...BadgeMetrics.kiloMaxReps).contains(set.side.standard.reps) {
                    best[item.name] = max(best[item.name] ?? 0, set.e1RM)
                }
            }
        }
        let club = KiloClub(lifts: BadgeMetrics.kiloLifts.map { KiloClub.Lift(name: $0, value: best[$0]) })
        kiloCache = club
        return club
    }

    /// Rekordliste und „Letztes Mal“ für das laufende Training. Gehört sie zu einem anderen Training, neu anlegen.
    func liftHistory(for workout: Workout) -> HistoryBookCache {
        if let entry = liftHistoryCache, entry.owner === workout {
            return entry.cache
        }
        let fresh = HistoryBookCache()
        liftHistoryCache = (workout, fresh)
        return fresh
    }

    /// Alles verwerfen, auch die Kopien. Nötig, wenn ein abgeschlossenes Training inhaltlich geändert
    /// wurde (z. B. in `WorkoutEditView`). Nicht nötig nach einem neuen oder gelöschten Training,
    /// das erkennt der Zwischenspeicher selbst an der geänderten Trainingsliste.
    func invalidate() {
        cached = nil
        cachedKey = nil
        lastSetsIndex = nil
        recentSetsIndex = nil
        maxIndex = nil
        snapshots = [:]
        liftHistoryCache = nil
        version += 1
    }
}

/// Geschätztes Maximum (1RM) einer Übung, siehe `ProgressCache.estimatedMax(for:engine:)`.
/// Summe der geschätzten Maxima aus Kniebeuge, Bankdrücken und Kreuzheben mit der nächsten Stufe.
struct KiloClub {
    struct Lift: Identifiable {
        let name: String
        let value: Double?
        var id: String { name }
    }

    let lifts: [Lift]

    var total: Double { lifts.reduce(0) { $0 + ($1.value ?? 0) } }
    var hasData: Bool { total > 0 }
    /// Nächste Stufe. `nil` = höchste Stufe erreicht.
    var nextGoal: Double? { BadgeMetrics.kiloGoals.first { $0 > total } }
    /// Fortschritt von der letzten erreichten Stufe zur nächsten (0–1).
    var progress: Double {
        guard let nextGoal else { return 1 }
        let start = BadgeMetrics.kiloGoals.last { $0 <= total } ?? 0
        return (total - start) / max(nextGoal - start, 1)
    }
}

struct EstimatedMax {
    static let recentWeeks = 12
    let value: Double
    /// Aus den letzten 12 Wochen. `false` = älter, in der Übungsauswahl blasser.
    let recent: Bool
}
