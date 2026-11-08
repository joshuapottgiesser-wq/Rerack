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
    /// Startgewicht gilt nur, solange es für die Übung noch keinen Verlauf gibt. Bewusst niedrig
    /// (Langhantel = leere Stange, 20 kg), damit Anfänger nicht mit 60 kg Bankdrücken starten
    /// (Joshi, 27.10.2026). Hochstellen geht schnell, zu schwer vorbelegt wirkt abschreckend.
    static let library: [(name: String, muscle: String, equipment: String, startWeight: Double)] = [
        ("Bankdrücken", "Brust", "Langhantel", 20),
        ("Schrägbankdrücken", "Brust", "Kurzhantel", 10),
        ("Butterfly", "Brust", "Maschine", 20),
        ("Dips", "Brust", "Körpergewicht", 0),
        ("Klimmzüge", "Rücken", "Körpergewicht", 0),
        ("Langhantelrudern", "Rücken", "Langhantel", 20),
        ("Latzug", "Rücken", "Kabelzug", 30),
        ("T-Bar-Rudern", "Rücken", "Langhantel", 20),
        ("Face Pulls", "Schultern", "Kabelzug", 10),
        ("Kniebeuge", "Beine", "Langhantel", 20),
        ("Beinpresse", "Beine", "Maschine", 60),
        ("Rumänisches Kreuzheben", "Beine", "Langhantel", 20),
        ("Kreuzheben", "Rücken", "Langhantel", 20),
        ("Wadenheben", "Beine", "Maschine", 30),
        ("Beinbeuger", "Beine", "Maschine", 20),
        ("Beinstrecker", "Beine", "Maschine", 20),
        ("Schulterdrücken", "Schultern", "Kurzhantel", 8),
        ("Seitheben", "Schultern", "Kurzhantel", 4),
        ("Bizepscurls", "Arme", "Kurzhantel", 8),
        ("Scottcurls", "Arme", "Langhantel", 10),
        ("Hammercurls", "Arme", "Kurzhantel", 8),
        ("Trizepsdrücken", "Arme", "Kabelzug", 15),
        ("Trizepsstrecken über Kopf", "Arme", "Kabelzug", 10),
        ("Plank", "Rumpf", "Körpergewicht", 0),
        ("Kabel-Crunches", "Rumpf", "Kabelzug", 20),
        // Seit 08.11.2026 (Joshi: die ~50 bekanntesten Gym-Übungen, Abgleich mit der Beliebtheits-Liste von
        // Strengthlog und den Strong-Namen). Namen wie in den Varianten von `StalledLifts`, damit der Abgleich klappt.
        // Bestehende Installationen bekommen sie über `applyUpdates` (Revision 3).
        ("Kurzhantel-Bankdrücken", "Brust", "Kurzhantel", 10),
        ("Schrägbankdrücken mit Langhantel", "Brust", "Langhantel", 20),
        ("Brustpresse", "Brust", "Maschine", 20),
        ("Flys am Kabelzug", "Brust", "Kabelzug", 5),
        ("Kurzhantel-Flys", "Brust", "Kurzhantel", 6),
        ("Liegestütze", "Brust", "Körpergewicht", 0),
        ("Kurzhantelrudern", "Rücken", "Kurzhantel", 10),
        ("Rudern am Kabelzug", "Rücken", "Kabelzug", 25),
        ("Rudern an der Maschine", "Rücken", "Maschine", 25),
        ("Klimmzüge im Untergriff", "Rücken", "Körpergewicht", 0),
        ("Shrugs", "Rücken", "Langhantel", 20),
        ("Hyperextensions", "Rücken", "Körpergewicht", 0),
        ("Frontkniebeuge", "Beine", "Langhantel", 20),
        ("Hackenschmidt-Kniebeuge", "Beine", "Maschine", 20),
        ("Bulgarische Kniebeuge", "Beine", "Kurzhantel", 6),
        ("Ausfallschritte", "Beine", "Kurzhantel", 6),
        ("Goblet Squat", "Beine", "Kurzhantel", 10),
        ("Hip Thrust", "Beine", "Langhantel", 20),
        ("Sumo-Kreuzheben", "Beine", "Langhantel", 20),
        ("Trap-Bar-Kreuzheben", "Beine", "Langhantel", 20),
        ("Abduktoren-Maschine", "Beine", "Maschine", 20),
        ("Adduktoren-Maschine", "Beine", "Maschine", 20),
        ("Schulterdrücken mit Langhantel", "Schultern", "Langhantel", 20),
        ("Schulterdrücken an der Maschine", "Schultern", "Maschine", 15),
        ("Arnold Press", "Schultern", "Kurzhantel", 6),
        ("Seitheben am Kabelzug", "Schultern", "Kabelzug", 5),
        ("Reverse Butterfly", "Schultern", "Maschine", 15),
        ("Frontheben", "Schultern", "Kurzhantel", 4),
        ("Aufrechtes Rudern", "Schultern", "Langhantel", 20),
        ("Enges Bankdrücken", "Arme", "Langhantel", 20),
        ("Langhantelcurls", "Arme", "Langhantel", 10),
        ("Curls am Kabelzug", "Arme", "Kabelzug", 10),
        ("Konzentrationscurls", "Arme", "Kurzhantel", 6),
        ("Skullcrusher", "Arme", "Langhantel", 10),
        ("Trizeps-Kickbacks", "Arme", "Kurzhantel", 4),
        ("Crunches", "Rumpf", "Körpergewicht", 0),
        ("Hängendes Beinheben", "Rumpf", "Körpergewicht", 0),
        ("Russian Twists", "Rumpf", "Körpergewicht", 0),
        ("Bauchroller", "Rumpf", "Sonstiges", 0)
    ]

    static let muscles = ["Brust", "Rücken", "Beine", "Schultern", "Arme", "Rumpf"]

    static let templates: [(name: String, exercises: [String])] = [
        // Seit 27.10.2026 statt Push/Pull/Beine (Joshi): Ganzkörper A/B für 2–3 Trainings pro Woche,
        // Ober-/Unterkörper für 4. So wird jede Muskelgruppe zweimal pro Woche trainiert.
        // Ganzkörper A und B seit 04.11.2026 (Joshi): A mit Kniebeuge + Beinbeuger, Schrägbank,
        // Klimmzüge + Langhantelrudern, Schulterdrücken, Scottcurls + Trizepsdrücken, Kabel-Crunches;
        // B als Gegenstück mit Kreuzheben + Beinstrecker, Butterfly, Klimmzüge + T-Bar-Rudern, Seitheben,
        // Hammercurls + Trizepsstrecken. Grundübungen zuerst, Isolation am Ende.
        // Bestehende Installationen bekommen das über `applyUpdates`.
        ("Ganzkörper A", ["Kniebeuge", "Schrägbankdrücken", "Klimmzüge", "Langhantelrudern", "Schulterdrücken",
                          "Beinbeuger", "Scottcurls", "Trizepsdrücken", "Kabel-Crunches"]),
        ("Ganzkörper B", ["Kreuzheben", "Klimmzüge", "T-Bar-Rudern", "Butterfly", "Seitheben",
                          "Beinstrecker", "Hammercurls", "Trizepsstrecken über Kopf"]),
        ("Oberkörper", ["Bankdrücken", "Langhantelrudern", "Schulterdrücken", "Latzug", "Bizepscurls", "Trizepsdrücken"]),
        ("Unterkörper", ["Kniebeuge", "Rumänisches Kreuzheben", "Beinpresse", "Wadenheben", "Plank"])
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
        if count == 0 {
            seed(context)
        }
        applyUpdates(context)
    }

    @MainActor
    private static func seed(_ context: ModelContext) {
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

    // MARK: Updates für bestehende Installationen

    /// Stand der Startdaten, bis zu dem `applyUpdates` schon gelaufen ist (UserDefaults).
    private static let revisionKey = "seedRevision"

    /// Änderungen an den Startdaten, eine Revision pro Eintrag, nur anhängen. `exercises` = neue
    /// Standardübungen, `templates` = Vorlage plus alle früheren Standard-Fassungen, die ersetzt werden dürfen.
    private static let updates: [(exercises: [String], templates: [(name: String, replaces: [[String]])])] = [
        // 1 (04.11.2026): neue Ganzkörper A (erste Fassung)
        (["Beinbeuger", "Kabel-Crunches"],
         [("Ganzkörper A", [["Kniebeuge", "Bankdrücken", "Langhantelrudern", "Schulterdrücken", "Plank"]])]),
        // 2 (04.11.2026): Ganzkörper A mit Rudern und Armen, neue Ganzkörper B
        (["Scottcurls", "Hammercurls", "Trizepsstrecken über Kopf", "Beinstrecker", "T-Bar-Rudern"],
         [("Ganzkörper A", [["Kniebeuge", "Bankdrücken", "Langhantelrudern", "Schulterdrücken", "Plank"],
                            ["Kniebeuge", "Schrägbankdrücken", "Klimmzüge", "Schulterdrücken", "Beinbeuger", "Kabel-Crunches"]]),
          ("Ganzkörper B", [["Rumänisches Kreuzheben", "Schrägbankdrücken", "Latzug", "Beinpresse", "Face Pulls"]])]),
        // 3 (08.11.2026): bekannteste Gym-Übungen, die noch fehlten
        (["Kurzhantel-Bankdrücken", "Schrägbankdrücken mit Langhantel", "Brustpresse", "Flys am Kabelzug", "Kurzhantel-Flys", "Liegestütze", "Kurzhantelrudern", "Rudern am Kabelzug", "Rudern an der Maschine", "Klimmzüge im Untergriff", "Shrugs", "Hyperextensions", "Frontkniebeuge", "Hackenschmidt-Kniebeuge", "Bulgarische Kniebeuge", "Ausfallschritte", "Goblet Squat", "Hip Thrust", "Sumo-Kreuzheben", "Trap-Bar-Kreuzheben", "Abduktoren-Maschine", "Adduktoren-Maschine", "Schulterdrücken mit Langhantel", "Schulterdrücken an der Maschine", "Arnold Press", "Seitheben am Kabelzug", "Reverse Butterfly", "Frontheben", "Aufrechtes Rudern", "Enges Bankdrücken", "Langhantelcurls", "Curls am Kabelzug", "Konzentrationscurls", "Skullcrusher", "Trizeps-Kickbacks", "Crunches", "Hängendes Beinheben", "Russian Twists", "Bauchroller"], [])
    ]

    /// Bringt neue Standardübungen und geänderte Standardvorlagen einmalig auch auf bestehende Installationen,
    /// ohne neue Schema-Version (nur neue Zeilen bzw. geänderte Werte). Eigene Übungen und von Hand
    /// bearbeitete Vorlagen bleiben unangetastet: Eine Vorlage wird nur ersetzt, wenn sie noch genau einer
    /// früheren Standard-Fassung entspricht. Bei Neuinstallationen ist alles schon da, dann ändert sich nichts.
    @MainActor
    private static func applyUpdates(_ context: ModelContext) {
        let defaults = UserDefaults.standard
        let done = max(0, defaults.integer(forKey: revisionKey))
        guard done < updates.count else { return }
        let pending = updates[done...]

        var existing = Set(((try? context.fetch(FetchDescriptor<Exercise>())) ?? []).map { $0.name.lowercased() })
        for name in pending.flatMap({ $0.exercises }) where !existing.contains(name.lowercased()) {
            guard let entry = library.first(where: { $0.name == name }) else { continue }
            // Aus einem Strong-Import gibt es die Übung vielleicht schon als eigene Übung mit englischem Namen
            // (z. B. „Hip Thrust (Barbell)“), weil sie damals nicht in der Bibliothek war. Dann keine zweite anlegen,
            // sonst stünde sie doppelt in der Auswahl und der Verlauf wäre auf zwei Namen verteilt.
            if StrongImport.strongNames(for: name).contains(where: { existing.contains($0) }) { continue }
            context.insert(Exercise(name: entry.name, muscle: entry.muscle, equipment: entry.equipment))
            existing.insert(name.lowercased())
        }

        let saved = (try? context.fetch(FetchDescriptor<WorkoutTemplate>())) ?? []
        for update in pending.flatMap({ $0.templates }) {
            guard let current = templates.first(where: { $0.name == update.name })?.exercises else { continue }
            for template in saved where template.name == update.name && update.replaces.contains(template.exerciseNames) {
                template.exerciseNames = current
            }
        }

        try? context.save()
        defaults.set(updates.count, forKey: revisionKey)
    }

    static func roundToPlate(_ value: Double) -> Double {
        (value / 2.5).rounded() * 2.5
    }
}

/// Baut neue Übungen mit sinnvollen Startwerten (Werte vom letzten Mal).
/// `@MainActor`, weil es den Zwischenspeicher (`ProgressCache`) liest. Alle Aufrufer sind Ansichten.
@MainActor
enum WorkoutBuilder {
    /// Legt ein neues Training mit diesen Übungen an und speichert es. Öffnen muss es der Aufrufer.
    static func makeWorkout(title: String, names: [String], history: [Workout], context: ModelContext) -> Workout {
        let library = (try? context.fetch(FetchDescriptor<Exercise>())) ?? []
        let workout = Workout(title: title)
        context.insert(workout)
        for (index, name) in names.enumerated() {
            let muscle = library.first { $0.name == name }?.muscle ?? SeedData.muscle(for: name)
            let item = makeItem(order: index, name: name, muscle: muscle, history: history)
            workout.items.append(item)
        }
        try? context.save()
        return workout
    }

    static func makeItem(order: Int, name: String, muscle: String, history: [Workout]) -> WorkoutExercise {
        let item = WorkoutExercise(order: order, name: name, muscle: muscle)
        let previous = lastSides(for: name, history: history)
        let split = ExerciseSides.isSplit(name)
        if previous.isEmpty {
            let weight = SeedData.startWeight(for: name)
            for index in 0..<3 {
                let set = SetEntry(index: index, weight: weight, reps: 8)
                if split {
                    set.rightWeight = weight
                    set.rightReps = 8
                }
                item.sets.append(set)
            }
        } else {
            for (index, old) in previous.enumerated() {
                if split {
                    // Getrennte Seiten: Beide Seiten bekommen die Wiederholungen der stärkeren Seite vom
                    // letzten Mal als Ziel. Der Rekord der einen Seite ist der Anspruch für die andere (Joshi).
                    // War der Satz letztes Mal zusammen, starten beide Seiten mit demselben Wert.
                    let target = max(old.left.reps, old.right.reps)
                    let set = SetEntry(index: index, weight: old.weight, reps: target)
                    set.rightWeight = old.right.weight
                    set.rightReps = target
                    item.sets.append(set)
                } else {
                    // Zusammen: der Standardwert (stärkere Seite), falls letztes Mal getrennt.
                    let standard = old.standard
                    item.sets.append(SetEntry(index: index, weight: standard.weight, reps: standard.reps))
                }
            }
        }
        return item
    }

    /// Werte der letzten Sätze dieser Übung. Schnell aus dem Zwischenspeicher, sonst wie früher aus dem Verlauf.
    static func lastSides(for name: String, history: [Workout]) -> [SetSides] {
        if let cached = ProgressCache.shared.lastSides(for: name) {
            return cached
        }
        return lastSets(for: name, history: history).map(\.side)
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
