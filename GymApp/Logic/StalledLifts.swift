//
//  StalledLifts.swift
//
//  Stagnierende Lifts mit Alternativen (Joshi, 04.11.2026). Ersetzt den alten Plateau-Hinweis in der Statistik,
//  der nur eine Übung nach 3 Wochen zeigte. Regeln:
//  - **Aktiv genutzt:** mindestens 3 Einheiten in den letzten 4 Wochen, die letzte höchstens 14 Tage her.
//    Übungen, die man gerade nicht macht, tauchen nicht auf.
//  - **Stagniert:** seit mindestens 6 Wochen kein neues bestes e1RM (Epley, nur Sätze mit Gewicht).
//  - **Pausen verzeihen:** Liegen mehr als 4 Wochen zwischen zwei Einheiten der Übung, beginnt die Rechnung
//    danach neu. Sonst stünde nach jedem Comeback jede Übung als „stagniert“ da.
//  - **Alternativen:** feste Varianten-Liste nach Bewegung (deutsche Namen und Strong-Namen). Varianten, die
//    schon im eigenen Verlauf stehen, kommen zuerst. Ohne Eintrag: andere Übung derselben Muskelgruppe.
//  Alles wird aus dem Verlauf berechnet, nichts gespeichert.
//

import Foundation

/// Eine Einheit einer Übung: Datum und bestes e1RM.
struct StallPoint: Identifiable {
    let date: Date
    let value: Double
    var id: Date { date }
}

/// Vorschlag statt der stagnierenden Übung.
struct LiftAlternative: Hashable {
    /// Anzeigename in der aktuellen Sprache.
    let name: String
    /// Steht schon im eigenen Verlauf („Kennst du schon“).
    let known: Bool
}

struct StalledLift: Identifiable {
    let exercise: String
    let muscle: String
    /// Ganze Wochen seit dem letzten neuen Bestwert.
    let weeks: Int
    let best: Double
    let bestDate: Date
    /// Einheiten seit dem letzten Bestwert (ohne den Bestwert selbst).
    let sessionsSinceBest: Int
    /// Einheiten der letzten 12 Wochen für die Kurve in der Großansicht.
    let points: [StallPoint]
    let alternatives: [LiftAlternative]
    var id: String { exercise }
}

enum StalledLifts {
    /// Zeitraum und Einheiten für „aktiv genutzt“ (Joshi: 3× in 4 Wochen).
    static let activeDays = 28
    static let activeSessions = 3
    /// Letzte Einheit höchstens so lange her.
    static let maxDaysSinceLast = 14
    /// Ab so vielen Tagen ohne neuen Bestwert gilt eine Übung als stagniert (Joshi: 6 Wochen).
    static let stallDays = 42
    /// Längere Pause in einer Übung: Rechnung beginnt danach neu (wie beim Coach).
    static let restartGapDays = 28
    /// Kleinere Sprünge im e1RM zählen nicht als Verbesserung (gleich wie beim alten Plateau-Hinweis).
    static let tolerance = 0.5
    static let maxAlternatives = 3

    static func find(snapshots: [WorkoutSnapshot], now: Date, calendar: Calendar) -> [StalledLift] {
        // Pro Übung das beste e1RM jeder Einheit, älteste zuerst (`snapshots` ist aufsteigend sortiert).
        var sessions: [String: [StallPoint]] = [:]
        var muscles: [String: String] = [:]
        for workout in snapshots {
            for item in workout.items {
                let best = item.doneSets.filter { $0.weight > 0 }.map(\.e1RM).max() ?? 0
                guard best > 0 else { continue }
                sessions[item.name, default: []].append(StallPoint(date: workout.startedAt, value: best))
                muscles[item.name] = item.muscle
            }
        }

        func days(_ start: Date, _ end: Date) -> Int {
            calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: end)).day ?? 0
        }

        var result: [StalledLift] = []
        for (name, points) in sessions {
            guard let last = points.last, days(last.date, now) <= maxDaysSinceLast else { continue }
            guard points.filter({ days($0.date, now) < activeDays }).count >= activeSessions else { continue }

            // Nach der letzten langen Pause neu anfangen.
            var start = 0
            for i in points.indices.dropFirst() where days(points[i - 1].date, points[i].date) > restartGapDays {
                start = i
            }
            let segment = points[start...]
            guard var best = segment.first else { continue }
            var sinceBest = 0
            for point in segment.dropFirst() {
                if point.value > best.value + tolerance {
                    best = point
                    sinceBest = 0
                } else {
                    sinceBest += 1
                }
            }
            let stalled = days(best.date, now)
            guard stalled >= stallDays else { continue }

            let muscle = muscles[name] ?? "Sonstiges"
            result.append(StalledLift(
                exercise: name,
                muscle: muscle,
                weeks: stalled / 7,
                best: (best.value * 10).rounded() / 10,
                bestDate: best.date,
                sessionsSinceBest: sinceBest,
                points: segment.filter { days($0.date, now) <= 84 },
                alternatives: alternatives(for: name, muscle: muscle, known: muscles)
            ))
        }
        return result.sorted { $0.weeks == $1.weeks ? $0.exercise < $1.exercise : $0.weeks > $1.weeks }
    }

    // MARK: Alternativen

    /// Variante mit deutschem und englischem Namen. `stored` = Name in der Bibliothek, falls es sie dort gibt
    /// (dann zeigt `Names.show` den richtigen Namen und der Abgleich mit dem Verlauf klappt).
    private struct Variant {
        let de: String
        let en: String
        var stored: String? = nil

        static func library(_ name: String) -> Variant {
            Variant(de: name, en: Names.englishName(name), stored: name)
        }
    }

    /// Bewegung: Muster für den Namen (deutsch und Strong) und Varianten. Reihenfolge zählt, spezifische
    /// Muster zuerst (Reverse Fly vor Flys, Upright Row vor Rudern, Wadenheben vor Beinpresse, Schrägbank vor Bankdrücken, Rumänisches Kreuzheben vor Kreuzheben, Beinbeuger vor Curls).
    private static let table: [(pattern: String, variants: [Variant])] = [
        ("face pull|rear delt|reverse fly|reverse pec", [
            .library("Face Pulls"),
            Variant(de: "Reverse Butterfly", en: "Reverse Pec Deck"),
            Variant(de: "Vorgebeugtes Seitheben", en: "Bent-Over Lateral Raise")
        ]),
        ("lateral raise|seitheben|upright|aufrechtes rudern", [
            Variant(de: "Seitheben am Kabelzug", en: "Cable Lateral Raise"),
            Variant(de: "Seitheben an der Maschine", en: "Lateral Raise (Machine)"),
            .library("Seitheben")
        ]),
        ("calf|wade", [
            Variant(de: "Wadenheben sitzend", en: "Seated Calf Raise"),
            Variant(de: "Wadenheben an der Beinpresse", en: "Calf Press (Leg Press)"),
            .library("Wadenheben")
        ]),
        ("incline|schrägbank", [
            .library("Schrägbankdrücken"),
            Variant(de: "Schrägbankdrücken mit Langhantel", en: "Incline Bench Press (Barbell)"),
            .library("Bankdrücken"),
            Variant(de: "Schrägbankdrücken an der Maschine", en: "Incline Chest Press (Machine)")
        ]),
        ("bench press|bankdrücken|chest press|brustpresse", [
            Variant(de: "Kurzhantel-Bankdrücken", en: "Bench Press (Dumbbell)"),
            .library("Schrägbankdrücken"),
            Variant(de: "Enges Bankdrücken", en: "Close-Grip Bench Press"),
            .library("Bankdrücken")
        ]),
        ("fly|flys|butterfly|pec deck|crossover", [
            Variant(de: "Flys am Kabelzug", en: "Cable Fly"),
            .library("Butterfly"),
            Variant(de: "Kurzhantel-Flys", en: "Dumbbell Fly")
        ]),
        ("\\bdips?\\b", [
            Variant(de: "Enges Bankdrücken", en: "Close-Grip Bench Press"),
            .library("Schrägbankdrücken")
        ]),
        ("front squat|frontkniebeuge", [
            .library("Kniebeuge"),
            Variant(de: "Hackenschmidt-Kniebeuge", en: "Hack Squat"),
            .library("Beinpresse")
        ]),
        ("hack", [
            .library("Kniebeuge"),
            .library("Beinpresse"),
            Variant(de: "Bulgarische Kniebeuge", en: "Bulgarian Split Squat")
        ]),
        ("split squat|bulgar|lunge|ausfallschritt", [
            .library("Kniebeuge"),
            .library("Beinpresse"),
            Variant(de: "Step-ups", en: "Step-ups")
        ]),
        ("squat|kniebeuge", [
            Variant(de: "Frontkniebeuge", en: "Front Squat"),
            Variant(de: "Pause-Kniebeuge", en: "Pause Squat"),
            Variant(de: "Hackenschmidt-Kniebeuge", en: "Hack Squat"),
            .library("Beinpresse")
        ]),
        ("leg press|beinpresse", [
            Variant(de: "Hackenschmidt-Kniebeuge", en: "Hack Squat"),
            .library("Kniebeuge"),
            Variant(de: "Bulgarische Kniebeuge", en: "Bulgarian Split Squat")
        ]),
        ("romanian|rumänisch|\\brdl\\b|stiff", [
            .library("Kreuzheben"),
            Variant(de: "Good Mornings", en: "Good Morning"),
            Variant(de: "Beinbeuger", en: "Leg Curl"),
            Variant(de: "Hip Thrust", en: "Hip Thrust")
        ]),
        ("deadlift|kreuzheben", [
            .library("Rumänisches Kreuzheben"),
            Variant(de: "Sumo-Kreuzheben", en: "Sumo Deadlift"),
            Variant(de: "Trap-Bar-Kreuzheben", en: "Trap Bar Deadlift"),
            Variant(de: "Defizit-Kreuzheben", en: "Deficit Deadlift")
        ]),
        ("hip thrust|glute bridge", [
            .library("Rumänisches Kreuzheben"),
            Variant(de: "Bulgarische Kniebeuge", en: "Bulgarian Split Squat"),
            Variant(de: "Glute Bridge", en: "Glute Bridge")
        ]),
        ("leg curl|beinbeuger", [
            .library("Rumänisches Kreuzheben"),
            Variant(de: "Nordic Curls", en: "Nordic Hamstring Curl"),
            Variant(de: "Beinbeuger sitzend", en: "Seated Leg Curl")
        ]),
        ("leg extension|beinstrecker", [
            Variant(de: "Bulgarische Kniebeuge", en: "Bulgarian Split Squat"),
            Variant(de: "Hackenschmidt-Kniebeuge", en: "Hack Squat"),
            .library("Beinpresse")
        ]),
        ("overhead press|shoulder press|schulterdrücken|military|push press|\\bohp\\b", [
            Variant(de: "Schulterdrücken mit Langhantel", en: "Overhead Press (Barbell)"),
            .library("Schulterdrücken"),
            Variant(de: "Landmine Press", en: "Landmine Press"),
            Variant(de: "Schulterdrücken an der Maschine", en: "Shoulder Press (Machine)")
        ]),
        ("pull ?up|chin ?up|klimmz|pulldown|latzug", [
            .library("Klimmzüge"),
            .library("Latzug"),
            Variant(de: "Latzug eng", en: "Close-Grip Lat Pulldown"),
            Variant(de: "Einarmiger Latzug", en: "Single-Arm Lat Pulldown")
        ]),
        ("row|rudern", [
            Variant(de: "Kurzhantelrudern", en: "Dumbbell Row"),
            Variant(de: "Rudern am Kabelzug", en: "Seated Cable Row"),
            Variant(de: "T-Bar-Rudern", en: "T-Bar Row"),
            Variant(de: "Brustgestütztes Rudern", en: "Chest-Supported Row"),
            .library("Langhantelrudern")
        ]),
        ("tricep|trizeps|pushdown|skull|french press", [
            Variant(de: "Trizepsdrücken über Kopf", en: "Overhead Triceps Extension"),
            Variant(de: "Skullcrusher", en: "Skull Crusher"),
            Variant(de: "Enges Bankdrücken", en: "Close-Grip Bench Press"),
            .library("Trizepsdrücken")
        ]),
        ("curl|bizeps", [
            Variant(de: "Hammercurls", en: "Hammer Curl"),
            Variant(de: "Schrägbank-Curls", en: "Incline Dumbbell Curl"),
            Variant(de: "Curls am Kabelzug", en: "Cable Curl"),
            Variant(de: "Scottcurls", en: "Preacher Curl"),
            .library("Bizepscurls")
        ])
    ]

    private static let families: [(pattern: NSRegularExpression?, variants: [Variant])] =
        table.map { (try? NSRegularExpression(pattern: $0.pattern, options: [.caseInsensitive]), $0.variants) }

    private static func family(of name: String) -> Int? {
        let range = NSRange(name.startIndex..., in: name)
        return families.firstIndex { $0.pattern?.firstMatch(in: name, range: range) != nil }
    }

    /// Erst Übungen derselben Bewegung aus dem eigenen Verlauf, dann die festen Varianten, ohne Eintrag
    /// andere Übungen derselben Muskelgruppe (Verlauf vor Bibliothek).
    /// `known` = Übungen mit Gewicht aus dem Verlauf und ihre Muskelgruppe.
    static func alternatives(for exercise: String, muscle: String, known: [String: String]) -> [LiftAlternative] {
        let own = exercise.lowercased()
        let knownLower = Set(known.keys.map { $0.lowercased() })
        var seen: Set<String> = [own]
        var result: [LiftAlternative] = []

        func add(_ name: String, known isKnown: Bool, keys: [String]) {
            let lower = keys.map { $0.lowercased() }
            guard result.count < maxAlternatives, lower.allSatisfy({ !seen.contains($0) }) else { return }
            lower.forEach { seen.insert($0) }
            result.append(LiftAlternative(name: name, known: isKnown))
        }

        if let index = family(of: exercise) {
            for other in known.keys.sorted() where other.lowercased() != own && family(of: other) == index {
                add(Names.show(other), known: true, keys: [other])
            }
            for variant in families[index].variants {
                let keys = [variant.stored ?? variant.de, variant.de, variant.en]
                let isKnown = keys.contains { knownLower.contains($0.lowercased()) }
                add(variant.stored.map(Names.show) ?? L(variant.de, variant.en), known: isKnown, keys: keys)
            }
        } else if muscle != "Sonstiges" {
            for other in known.keys.sorted() where other.lowercased() != own && known[other] == muscle {
                add(Names.show(other), known: true, keys: [other])
            }
            for entry in SeedData.library where entry.muscle == muscle && entry.equipment != "Körpergewicht" {
                add(Names.show(entry.name), known: knownLower.contains(entry.name.lowercased()), keys: [entry.name, Names.englishName(entry.name)])
            }
        }
        return result
    }
}

extension ProgressEngine {
    /// Aktiv genutzte Lifts ohne neuen Bestwert seit 6 Wochen, längste Stagnation zuerst.
    var stalledLifts: [StalledLift] {
        Self.measure("Stagnierende Lifts") {
            StalledLifts.find(snapshots: snapshots, now: now, calendar: calendar)
        }
    }
}
