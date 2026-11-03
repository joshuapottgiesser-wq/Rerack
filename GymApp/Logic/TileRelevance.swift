//
//  TileRelevance.swift
//
//  Welche kleinen Kacheln im Heute-Tab vorn stehen (Joshi, 03.11.2026: „nicht immer die gleichen Statistiken“).
//  Jede Kachel bekommt einen Grund, warum sie gerade wichtig ist, die zwei stärksten stehen vorn. Ohne Grund
//  gewinnen die Wunsch-Kacheln aus „Heute anpassen“. Alles wird aus der `ProgressEngine` berechnet, die Auswahl
//  ändert sich also nur, wenn sich die Lage ändert (Training, neuer Tag), nicht bei jedem Öffnen.
//

import Foundation

struct TileHighlight {
    let score: Int
    /// Kurzer Grund für die Kachel, z. B. „Neu“. Höchstens etwa 10 Zeichen, die Kachel ist schmal.
    let reason: String
}

enum TileRelevance {
    /// Schalter „Passend zur Lage wechseln“ in „Heute anpassen“. Standard an.
    static let autoKey = "dashboardAutoTiles"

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

    /// Zwei Stapel zum Durchwischen, je drei Kacheln. Vorn die zwei wichtigsten, dahinter der Rest
    /// abwechselnd verteilt, damit nie dieselbe Kachel in beiden Stapeln steht.
    static func stacks(preferred: [DashboardSmallTile], highlights: [DashboardSmallTile: TileHighlight], auto: Bool) -> [[DashboardSmallTile]] {
        func rank(_ tile: DashboardSmallTile) -> Int {
            let wish = preferred.firstIndex(of: tile).map { 10 - $0 } ?? 0
            return (auto ? highlights[tile]?.score ?? 0 : 0) + wish
        }
        let order = DashboardSmallTile.allCases.enumerated()
            .sorted { rank($0.element) == rank($1.element) ? $0.offset < $1.offset : rank($0.element) > rank($1.element) }
            .map(\.element)
        let rest = Array(order.dropFirst(2))
        let first = [order[0]] + rest.enumerated().filter { $0.offset % 2 == 0 }.map(\.element)
        let second = [order[1]] + rest.enumerated().filter { $0.offset % 2 == 1 }.map(\.element)
        return [first, second]
    }
}
