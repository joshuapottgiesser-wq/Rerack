//
//  DailyPhrase.swift
//
//  Kurze Überschrift auf dem Heute-Tab (Joshi, 05.11.2026). Ersetzt „Noch X Trainings bis zu deinem Wochenziel“,
//  weil das Wochen-Quadrat direkt darunter dasselbe zeigt. Erst gab es Tipps des Tages, Joshi wollte stattdessen
//  einen kurzen, griffigen Satz („Zeit, stärker zu werden“, „Hab Spaß!“).
//  Wechselt jeden Tag, ist am selben Tag für alle gleich und ohne Zufall. Alle Sätze passen auch zu einem
//  Ruhetag, weil „Ruhetag. Deine Muskeln wachsen jetzt.“ darunter stehen kann.
//

import Foundation

enum DailyPhrase {
    /// Satz für den Tag, in dem `date` liegt. Wechselt um Mitternacht.
    static func phrase(for date: Date = .now, calendar: Calendar = .current) -> String {
        let day = calendar.ordinality(of: .day, in: .era, for: date) ?? 0
        let all = phrases
        return all[((day % all.count) + all.count) % all.count]
    }

    private static var phrases: [String] {
        [
            L("Zeit, stärker zu werden.", "Time to get stronger."),
            L("Hab Spaß!", "Have fun!"),
            L("Heute zählt.", "Today counts."),
            L("Bock auf Eisen?", "Ready for some iron?"),
            L("Eine Wiederholung mehr.", "One more rep."),
            L("Stark bleiben.", "Stay strong."),
            L("Dranbleiben lohnt sich.", "Showing up pays off."),
        ]
    }
}
