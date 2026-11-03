//
//  TileRelevance.swift
//
//  Kurzer Hinweis an kleinen Widgets im Heute-Tab, warum sie gerade wichtig sind, z. B. „Neu“ oder „Noch 1“
//  (Joshi, 03.11.2026). Früher bestimmte die Stärke (`score`) auch, welche Kachel vorn stand; seit dem
//  Wackel-Modus hat jedes Widget seinen festen Platz, `score` bleibt für eine spätere Sortierung.
//

import Foundation

struct TileHighlight {
    let score: Int
    /// Kurzer Grund für die Kachel, z. B. „Neu“. Höchstens etwa 10 Zeichen, die Kachel ist schmal.
    let reason: String
}

enum TileRelevance {
    static func highlights(engine: ProgressEngine) -> [DashboardSmallTile: TileHighlight] {
        var result: [DashboardSmallTile: TileHighlight] = [:]
        let cal = engine.calendar
        let today = cal.startOfDay(for: engine.now)
        let done = engine.fullTrainingsThisWeek
        let goal = engine.weeklyGoal
        let trainedToday = engine.sessions(inWeekOf: engine.currentWeekStart)
            .contains { cal.isDate($0.startedAt, inSameDayAs: today) && $0.doneSetCount > 0 }

        // Kurz vor Wochenende fehlt genau ein Training: die Serie ist in Reichweite.
        if goal - done == 1, engine.todayIndex >= 4, !trainedToday {
            result[.streak] = TileHighlight(score: 90, reason: L("Noch 1", "1 to go"))
        } else if done >= goal, engine.streakWeeks > 0 {
            result[.streak] = TileHighlight(score: 60, reason: L("+1 Woche", "+1 week"))
        }

        if engine.recordsThisWeek > 0 {
            result[.records] = TileHighlight(score: 80, reason: L("Neu", "New"))
        }

        if trainedToday {
            result[.sets] = TileHighlight(score: 70, reason: L("Heute", "Today"))
        }

        let lastWeek = engine.weeksBack(2)[0]
        let lastVolume = engine.volume(inWeekOf: lastWeek)
        if lastVolume > 0, engine.volumeThisWeek > lastVolume {
            result[.volume] = TileHighlight(score: 50, reason: L("↑ Vorwoche", "↑ last wk"))
        }

        if let days = cal.range(of: .day, in: .month, for: today)?.count {
            let dayOfMonth = cal.component(.day, from: today)
            if days - dayOfMonth <= 2, engine.trainingDaysThisMonth > 0 {
                result[.trainingDays] = TileHighlight(score: 40, reason: L("Monatsende", "Month end"))
            }
        }

        // Ø der letzten 4 abgeschlossenen Wochen gegen die 4 davor.
        let weeks = engine.weeksBack(9).dropLast()
        let counts = weeks.map { Double(engine.sessions(inWeekOf: $0).count) }
        if counts.count == 8 {
            let before = counts.prefix(4).reduce(0, +)
            let recent = counts.suffix(4).reduce(0, +)
            if before > 0, recent > before {
                result[.averageWorkouts] = TileHighlight(score: 30, reason: L("Steigt", "Rising"))
            }
        }
        return result
    }
}
