//
//  Coach.swift
//
//  Coach (Pro, Joshi 01.11.2026): Vorschlag fürs heutige Gewicht und die Wiederholungen einer Übung,
//  berechnet nur aus den letzten zwei Einheiten dieser Übung, alles auf dem iPhone.
//  Regel „doppelte Progression“: erst die Wiederholungen bis zum oberen Ende des Bereichs aufbauen,
//  dann das Gewicht um einen Geräte-Schritt steigern und wieder unten im Bereich anfangen.
//  Der Wiederholungsbereich wird aus dem geschätzt, was jemand bei dieser Übung typischerweise macht.
//

import Foundation

struct CoachSuggestion: Equatable {
    enum Kind: Equatable {
        /// Letztes Mal alle Sätze am oberen Ende: Gewicht steigern.
        case increase
        /// Im Bereich: Wiederholungen aufbauen.
        case buildReps
        /// Zweimal unter dem Bereich: Gewicht halten.
        case hold
    }

    let kind: Kind
    let weight: Double
    let reps: Int
    let range: ClosedRange<Int>
    /// Ein Satz, warum. Wird im Lift-Fenster unter dem Vorschlag gezeigt.
    let reason: String
}

enum Coach {
    /// Übliche Bereiche für doppelte Progression. Gewählt nach den Wiederholungen, die jemand
    /// bei dieser Übung zuletzt meistens gemacht hat (Median).
    static func repRange(median: Int) -> ClosedRange<Int> {
        switch median {
        case ..<6: return 4...6
        case 6...7: return 6...8
        case 8...11: return 8...12
        default: return 12...15
        }
    }

    /// `last` = erledigte Sätze der letzten Einheit, `previous` = der Einheit davor (oder leer).
    /// `step` = Gewichtsschritt des Geräts. `nil`, wenn es nichts Sinnvolles vorzuschlagen gibt.
    static func suggest(last: [SetSides], previous: [SetSides], step: Double) -> CoachSuggestion? {
        guard let working = workingSets(last) else { return nil }
        let weight = working.weight
        let reps = working.reps
        guard let minReps = reps.min(), let maxReps = reps.max() else { return nil }
        let range = repRange(median: reps.sorted()[reps.count / 2])
        let bodyweight = weight <= 0

        // Alle Arbeitssätze am oberen Ende geschafft: steigern.
        if minReps >= range.upperBound {
            if bodyweight {
                return CoachSuggestion(kind: .buildReps, weight: 0, reps: InputLimits.reps(maxReps + 1), range: range,
                                       reason: L("Letztes Mal alle Sätze mit \(minReps)+ Wiederholungen. Heute eine mehr.",
                                                 "Last time every set had \(minReps)+ reps. One more today."))
            }
            return CoachSuggestion(kind: .increase, weight: InputLimits.weight(weight + step), reps: range.lowerBound, range: range,
                                   reason: L("Letztes Mal alle Sätze mit \(range.upperBound)+ Wiederholungen. Zeit für mehr Gewicht.",
                                             "Last time every set had \(range.upperBound)+ reps. Time for more weight."))
        }

        // Im Bereich: Wiederholungen aufbauen.
        if minReps >= range.lowerBound {
            let target = min(range.upperBound, minReps + 1)
            return CoachSuggestion(kind: .buildReps, weight: weight, reps: target, range: range,
                                   reason: L("Erst bis \(range.upperBound) Wiederholungen aufbauen, dann steigern.",
                                             "Build up to \(range.upperBound) reps first, then add weight."))
        }

        // Unter dem Bereich. War es beim selben Gewicht schon das zweite Mal, Gewicht bewusst halten.
        if let before = workingSets(previous), abs(before.weight - weight) < 0.01,
           let beforeMin = before.reps.min(), beforeMin < range.lowerBound {
            return CoachSuggestion(kind: .hold, weight: weight, reps: range.lowerBound, range: range,
                                   reason: L("Zweimal unter \(range.lowerBound) Wiederholungen. Gewicht halten und sauber wiederholen.",
                                             "Twice under \(range.lowerBound) reps. Keep the weight and make the reps clean."))
        }
        return CoachSuggestion(kind: .buildReps, weight: weight, reps: range.lowerBound, range: range,
                               reason: L("Letztes Mal unter \(range.lowerBound) Wiederholungen. Gleiches Gewicht, Ziel \(range.lowerBound).",
                                         "Last time under \(range.lowerBound) reps. Same weight, aim for \(range.lowerBound)."))
    }

    /// Arbeitssätze: alle Sätze mit dem höchsten Gewicht der Einheit (Aufwärmsätze mit weniger Gewicht fallen raus).
    /// Bei getrennten Seiten zählt die stärkere Seite (`standard`), wie überall in der App.
    private static func workingSets(_ sets: [SetSides]) -> (weight: Double, reps: [Int])? {
        guard let top = sets.map({ $0.standard.weight }).max() else { return nil }
        let reps = sets.filter { abs($0.standard.weight - top) < 0.01 }.map { $0.standard.reps }
        return reps.isEmpty ? nil : (top, reps)
    }
}
