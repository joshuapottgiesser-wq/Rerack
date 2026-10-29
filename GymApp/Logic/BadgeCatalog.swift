//
//  BadgeCatalog.swift
//
//  Die Abzeichen an einer Stelle (29.10.2026): „Erfolge“ und der Moment nach dem Strong-Import
//  („X Abzeichen geschmiedet“) nutzen dieselben Regeln. Vorher stand die Liste in `AchievementsView`.
//  Abzeichen werden weiter bei jedem Öffnen aus dem Verlauf berechnet; dauerhaft speichern kommt mit `SchemaV3`.
//

import Foundation

/// Ein Abzeichen mit seinem aktuellen Zustand.
struct AwardBadge: Identifiable, Equatable {
    let id: String
    let title: String
    let detail: String
    let symbol: String
    let unlocked: Bool
}

/// Auf dem Haupt-Thread, weil „Angekommen“ `StarterStep` liest (ebenfalls `@MainActor`).
/// Aufgerufen wird es nur aus Ansichten und dem Import-Task, die dort ohnehin laufen.
@MainActor
enum BadgeCatalog {
    /// Abzeichen, das an der Einführung hängt, nicht an Trainings.
    static let introBadgeID = "arrived"

    static func badges(engine: ProgressEngine) -> [AwardBadge] {
        let count = engine.workouts.count
        let records = engine.recordDates.count
        let tons = engine.totalVolume / 1000
        return [
            // Erstes Abzeichen schon mit dem Startbildschirm (Joshi, 27.10.2026: nicht bei null anfangen).
            AwardBadge(id: introBadgeID, title: L("Angekommen", "Arrived"), detail: L("Einführung", "Intro"), symbol: "flag.checkered", unlocked: StarterStep.arrivedBadgeUnlocked),
            AwardBadge(id: "first", title: L("Erster Schritt", "First step"), detail: L("1 Training", "1 workout"), symbol: "figure.strengthtraining.traditional", unlocked: count >= 1),
            AwardBadge(id: "ten", title: L("Dranbleiber", "Regular"), detail: L("10 Trainings", "10 workouts"), symbol: "10.circle.fill", unlocked: count >= 10),
            AwardBadge(id: "fifty", title: L("Eiserner Wille", "Iron will"), detail: L("50 Trainings", "50 workouts"), symbol: "50.circle.fill", unlocked: count >= 50),
            // Längste je erreichte Serie, nicht die aktuelle: Ein Abzeichen geht durch eine Pause nicht verloren.
            AwardBadge(id: "streak4", title: L("Feuer", "On fire"), detail: L("4 Wochen Streak", "4-week streak"), symbol: "flame.fill", unlocked: engine.longestStreakWeeks >= 4),
            AwardBadge(id: "record", title: L("Rekordjäger", "Record hunter"), detail: L("Erster Rekord", "First record"), symbol: "trophy.fill", unlocked: records >= 1),
            AwardBadge(id: "hundred", title: L("100 Tonnen", "100 tonnes"), detail: L("Gesamtvolumen", "Total volume"), symbol: "scalemass.fill", unlocked: tons >= 100)
        ]
    }

    /// Abzeichen, die durch Trainings freigeschaltet sind (ohne das Einführungs-Abzeichen).
    static func trainingUnlockedIDs(engine: ProgressEngine) -> Set<String> {
        Set(badges(engine: engine).filter { $0.unlocked && $0.id != introBadgeID }.map(\.id))
    }
}
