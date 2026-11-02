//
//  WeeklyPlan.swift
//
//  Welche Vorlage an welchem Wochentag vorgeschlagen wird (Joshi, 02.11.2026). Nur ein Vorschlag:
//  Der Plan zählt für nichts, es gibt kein „verpasst“, keine Mitteilung und keinen Einfluss auf XP,
//  Serie, Wochenziel oder Comeback. Ein Tag hat höchstens eine Vorlage, eine Vorlage beliebig viele Tage.
//  Liegt als JSON in UserDefaults (Wochentag 0 = Montag → Vorlagen-Name), damit keine Datenbank-Migration
//  nötig ist. Beim Umbenennen und Löschen einer Vorlage deshalb `rename` bzw. `remove` aufrufen.
//

import Foundation

enum WeeklyPlan {
    static let key = "weeklyPlan"

    static func days(from raw: String) -> [Int: String] {
        guard let data = raw.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([String: String].self, from: data) else { return [:] }
        var result: [Int: String] = [:]
        for (day, name) in decoded {
            if let index = Int(day), (0..<7).contains(index) {
                result[index] = name
            }
        }
        return result
    }

    private static func raw(from days: [Int: String]) -> String {
        var encoded: [String: String] = [:]
        for (day, name) in days {
            encoded[String(day)] = name
        }
        guard let data = try? JSONEncoder().encode(encoded) else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    private static var current: [Int: String] {
        get { days(from: UserDefaults.standard.string(forKey: key) ?? "") }
        set { UserDefaults.standard.set(raw(from: newValue), forKey: key) }
    }

    /// Tage einer Vorlage. Mit `raw` aus `@AppStorage`, damit Ansichten sich bei Änderungen neu zeichnen.
    static func days(of name: String, raw: String) -> Set<Int> {
        Set(days(from: raw).filter { $0.value == name }.keys)
    }

    /// Vorlage eines Wochentags, falls sie noch existiert.
    static func template(forWeekday day: Int, raw: String, in templates: [WorkoutTemplate]) -> WorkoutTemplate? {
        guard let name = days(from: raw)[day] else { return nil }
        return templates.first { $0.name == name }
    }

    /// Setzt genau diese Tage für die Vorlage. Ein Tag einer anderen Vorlage wechselt hierher.
    static func assign(days newDays: Set<Int>, to name: String) {
        var plan = current
        for (day, planned) in plan where planned == name && !newDays.contains(day) {
            plan[day] = nil
        }
        for day in newDays {
            plan[day] = name
        }
        current = plan
    }

    static func rename(_ oldName: String, to newName: String) {
        var plan = current
        for (day, planned) in plan where planned == oldName {
            plan[day] = newName
        }
        current = plan
    }

    static func remove(_ name: String) {
        current = current.filter { $0.value != name }
    }

    /// Heutiger Wochentag, 0 = Montag, wie `ProgressEngine.todayIndex`.
    static var todayIndex: Int {
        (ProgressEngine.makeCalendar().component(.weekday, from: .now) + 5) % 7
    }

    static func shortLabel(_ day: Int) -> String {
        let german = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]
        let english = ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
        return L(german[day], english[day])
    }

    static func fullLabel(_ day: Int) -> String {
        let german = ["Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag", "Sonntag"]
        let english = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
        return L(german[day], english[day])
    }
}
