//
//  Coach.swift
//
//  Coach (Pro). Regeln von Joshi (01.11.2026), Schwerpunkt Progressive Overload:
//  - Läuft das Training normal voran, sagt der Coach **nichts**. Kein „mach eine Wiederholung mehr“:
//    Man versucht ohnehin, mit dem Gewicht so viele Wiederholungen wie möglich zu schaffen.
//  - **Steigern:** Mit dem aktuellen Gewicht 2 Wiederholungen mehr geschafft als beim ersten Mal mit diesem
//    Gewicht → einen Geräte-Schritt hoch. Angelehnt an ACSM (2009: 2–10 % mehr Last, wenn 1–2 Wdh. über dem
//    Ziel gehen) und die „2-für-2-Regel“ der NSCA (die verlangt das zweimal hintereinander, Joshi wollte schon
//    beim ersten Mal hochgehen). Erst ab 7 Wdh. (Joshi, 04.11.2026: bei 6 Wdh. noch nicht steigern).
//  - **Plateau** (3 Wochen und mindestens 3 Einheiten mit demselben Gewicht ohne neue Bestleistung) ab 7 Wdh.
//    → Gewicht hoch, neuer Reiz. Bei weniger Wdh. schweigt der Coach.
//  - Der „leichte Tag“ gegen Plateaus ist raus (Joshi, 01.11.2026): dafür gibt es keine direkte Studie.
//  - Nach einer Pause über 4 Wochen schweigt der Coach, dann gilt der Comeback-Teil.
//  Gerechnet wird nur aus abgeschlossenen Trainings dieser Übung, alles auf dem iPhone.
//  Quellen und Grenzen der Studienlage: `docs/ENTSCHEIDUNGEN.md` → Rerack Pro → Coach.
//

import Foundation

/// Eine frühere Einheit einer Übung: Datum und erledigte Sätze.
struct CoachSession {
    let date: Date
    let sets: [SetSides]
}

struct CoachSuggestion: Equatable {
    enum Kind: Equatable {
        /// Mehr Wiederholungen als beim Einstieg mit diesem Gewicht oder Plateau ab 7 Wdh.: Gewicht hoch.
        case increase
    }

    let kind: Kind
    let weight: Double
    /// Ein bis zwei Sätze, warum. Wird im Lift-Fenster unter dem Vorschlag gezeigt.
    let reason: String
}

enum Coach {
    /// Wie lange ein Gewicht ohne neue Bestleistung bleiben muss, bis es als Plateau gilt (Joshi: 3 Wochen).
    static let plateauDays = 21
    /// Mindestens so viele Einheiten mit dem Gewicht seit der letzten Bestleistung, damit ein einzelnes
    /// Training in drei Wochen kein Plateau ist.
    static let plateauSessions = 3
    /// Erst ab so vielen Wiederholungen schlägt der Coach mehr Gewicht vor (Steigern und Plateau). Darunter würde
    /// mehr Gewicht die Wiederholungen nur weiter drücken, dann schweigt der Coach.
    static let minRepsToIncrease = 7
    /// Wiederholungen über dem Einstieg mit diesem Gewicht, ab denen gesteigert wird.
    static let repsToIncrease = 2
    /// Längere Pause: kein Vorschlag, die letzten Werte sagen dann wenig über heute.
    static let maxGapDays = 28

    /// `sessions` = frühere Einheiten dieser Übung, **neueste zuerst**. `step` = Gewichtsschritt des Geräts.
    /// `nil` = nichts vorzuschlagen, das ist der Normalfall.
    static func suggest(sessions: [CoachSession], step: Double, now: Date = .now) -> CoachSuggestion? {
        let summaries = sessions.compactMap(summary)
        guard let last = summaries.first, step > 0 else { return nil }
        // Körpergewicht: Gewicht lässt sich nicht in Schritten steigern, Wiederholungen sind schon das Maximum.
        guard last.weight > 0 else { return nil }
        guard days(from: last.date, to: now) <= maxGapDays else { return nil }

        // Einheiten mit dem aktuellen Gewicht, ohne Unterbrechung durch ein anderes Gewicht.
        let stretch = Array(summaries.prefix { same($0.weight, last.weight) })
        guard stretch.count >= 2, let entry = stretch.last else { return nil }

        // Steigern: 2 Wiederholungen mehr als beim Einstieg mit diesem Gewicht.
        if last.reps >= entry.reps + repsToIncrease, last.reps >= minRepsToIncrease {
            return increase(from: last.weight, step: step,
                            reason: L("Mit \(Fmt.kg(last.weight)) kg von \(entry.reps) auf \(last.reps) Wiederholungen. Zeit für mehr Gewicht.",
                                      "\(entry.reps) to \(last.reps) reps with \(Fmt.kg(last.weight)) kg. Time for more weight."))
        }

        // Plateau: seit der letzten Bestleistung mit diesem Gewicht mindestens 3 Wochen und 3 Einheiten.
        let best = stretch.map(\.reps).max() ?? last.reps
        guard let firstBest = stretch.lastIndex(where: { $0.reps == best }) else { return nil }
        let sinceBest = stretch[...firstBest]
        let weeks = days(from: stretch[firstBest].date, to: now) / 7
        guard days(from: stretch[firstBest].date, to: now) >= plateauDays, sinceBest.count >= plateauSessions else { return nil }

        guard best >= minRepsToIncrease else { return nil }
        return increase(from: last.weight, step: step,
                        reason: L("Seit \(weeks) Wochen \(best) Wiederholungen mit \(Fmt.kg(last.weight)) kg. Mehr Gewicht setzt einen neuen Reiz, auch wenn die Wiederholungen erst sinken.",
                                  "\(best) reps with \(Fmt.kg(last.weight)) kg for \(weeks) weeks. More weight sets a new stimulus, even if reps drop at first."))
    }

    // MARK: Regeln

    private static func increase(from weight: Double, step: Double, reason: String) -> CoachSuggestion? {
        let next = InputLimits.weight(weight + step)
        guard next > weight else { return nil }
        // ACSM empfiehlt 2–10 % pro Steigerung. Bei leichten Gewichten ist ein Geräte-Schritt oft mehr.
        let note = step / weight > 0.1
            ? L(" Großer Sprung für diese Übung, weniger Wiederholungen sind normal.", " Big jump for this exercise, fewer reps are normal.")
            : ""
        return CoachSuggestion(kind: .increase, weight: next, reason: reason + note)
    }

    // MARK: Hilfen

    /// Kennzahlen einer Einheit: höchstes Gewicht (Arbeitsgewicht, Aufwärmsätze fallen raus) und die meisten
    /// Wiederholungen mit diesem Gewicht. Bei getrennten Seiten zählt die stärkere Seite, wie überall in der App.
    private struct Summary {
        let date: Date
        let weight: Double
        let reps: Int
    }

    private static func summary(_ session: CoachSession) -> Summary? {
        guard let top = session.sets.map({ $0.standard.weight }).max() else { return nil }
        let reps = session.sets.filter { same($0.standard.weight, top) }.map { $0.standard.reps }.max() ?? 0
        return reps > 0 ? Summary(date: session.date, weight: top, reps: reps) : nil
    }

    private static func same(_ a: Double, _ b: Double) -> Bool {
        abs(a - b) < 0.01
    }

    private static func days(from start: Date, to end: Date) -> Int {
        Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: start),
                                        to: Calendar.current.startOfDay(for: end)).day ?? 0
    }
}
