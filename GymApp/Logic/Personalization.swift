//
//  Personalization.swift
//
//  Persönliche Einstellungen (Joshi, 02.11.2026): Name und Aufbau des Heute-Tabs.
//  Seit 03.11.2026 ist der Heute-Tab eine Widget-Seite wie der iPhone-Homescreen: Jede Statistik ist ein
//  Widget, das man im Wackel-Modus hinzufügt, entfernt und verschiebt. Gezeigt (und berechnet) wird nur,
//  was ausgewählt ist. Alles liegt in UserDefaults und bleibt auf dem iPhone, es ist keine Datenbank-Migration nötig.
//

import Foundation

/// Name für die Begrüßung. Freiwillig, leer heißt: keine Begrüßung.
enum UserProfile {
    static let nameKey = "userName"
    static let maxNameLength = 30

    /// Beim Tippen: nur die Länge begrenzen, damit Leerzeichen zwischen Vor- und Nachname möglich bleiben.
    static func limited(_ raw: String) -> String {
        String(raw.prefix(maxNameLength))
    }

    /// Beim Anzeigen: ohne Leerzeichen am Rand.
    static func display(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Inhalt der kleinen quadratischen Widgets. Gleiche Rohwerte wie die passenden `DashboardWidget`-Fälle.
enum DashboardSmallTile: String, CaseIterable, Identifiable {
    case streak, records, averageWorkouts, volume, sets, trainingDays

    var id: String { rawValue }
}

/// Alles, was auf dem Heute-Tab als Statistik stehen kann.
enum DashboardWidget: String, CaseIterable, Identifiable {
    case week
    case streak, records, averageWorkouts, volume, sets, trainingDays
    case kilo, strength, volumeChart, calendar, muscles, quests

    enum Size { case large, small, wide }

    var id: String { rawValue }

    var size: Size {
        switch self {
        case .week: return .large
        case .streak, .records, .averageWorkouts, .volume, .sets, .trainingDays: return .small
        case .kilo, .strength, .volumeChart, .calendar, .muscles, .quests: return .wide
        }
    }

    /// Kleines Widget: was es zeigt.
    var smallTile: DashboardSmallTile? { DashboardSmallTile(rawValue: rawValue) }

    var title: String {
        switch self {
        case .week: return L("Wochenziel", "Weekly goal")
        case .streak: return L("Streak", "Streak")
        case .records: return L("Rekorde diese Woche", "Records this week")
        case .averageWorkouts: return L("Ø Trainings pro Woche", "Avg. workouts per week")
        case .volume: return L("Volumen diese Woche", "Volume this week")
        case .sets: return L("Sätze diese Woche", "Sets this week")
        case .trainingDays: return L("Trainingstage im Monat", "Training days this month")
        case .kilo: return L("Kilo-Club", "Kilo club")
        case .strength: return L("Kraftkurve", "Strength curve")
        case .volumeChart: return L("Volumen-Verlauf", "Volume trend")
        case .calendar: return L("Trainingskalender", "Training calendar")
        case .muscles: return L("Muskelbalance", "Muscle balance")
        case .quests: return L("Wochen-Quests", "Weekly quests")
        }
    }

    var detail: String {
        switch self {
        case .week: return L("Trainings dieser Woche mit Wochentagen", "This week's workouts with weekdays")
        case .streak: return L("Wochen in Folge mit Wochenziel", "Weeks in a row with your goal")
        case .records: return L("Neue Bestwerte seit Montag", "New bests since Monday")
        case .averageWorkouts: return L("Schnitt der letzten 4 Wochen", "Average of the last 4 weeks")
        case .volume: return L("Bewegtes Gewicht seit Montag", "Weight moved since Monday")
        case .sets: return L("Erledigte Sätze seit Montag", "Sets done since Monday")
        case .trainingDays: return L("Tage mit vollem Training", "Days with a full workout")
        case .kilo: return L("Summe aus Kniebeuge, Bankdrücken, Kreuzheben", "Squat, bench and deadlift combined")
        case .strength: return L("Geschätztes Maximum über 8 Wochen", "Estimated max over 8 weeks")
        case .volumeChart: return L("Wochenvolumen über 8 Wochen", "Weekly volume over 8 weeks")
        case .calendar: return L("Trainingstage der letzten 12 Wochen", "Training days of the last 12 weeks")
        case .muscles: return L("Arbeitssätze pro Muskelgruppe", "Working sets per muscle group")
        case .quests: return L("Früher Start, Cardio, Schritte", "Early start, cardio, steps")
        }
    }

    var symbol: String {
        switch self {
        case .week: return "calendar.badge.checkmark"
        case .streak: return "flame.fill"
        case .records: return "trophy.fill"
        case .averageWorkouts: return "chart.bar.fill"
        case .volume, .volumeChart: return "scalemass.fill"
        case .sets: return "checklist"
        case .trainingDays, .calendar: return "calendar"
        case .kilo: return "dumbbell.fill"
        case .strength: return "chart.line.uptrend.xyaxis"
        case .muscles: return "figure.strengthtraining.traditional"
        case .quests: return "flag.fill"
        }
    }

    var sizeLabel: String {
        switch size {
        case .large: return L("Groß", "Large")
        case .small: return L("Klein", "Small")
        case .wide: return L("Breit", "Wide")
        }
    }
}

/// Eine Zeile des Heute-Tabs. Das große Widget nimmt bis zu zwei kleine direkt danach rechts neben sich,
/// weitere kleine stehen zu dritt in einer Reihe, breite allein.
enum WidgetRow: Identifiable {
    case bento(big: DashboardWidget, smalls: [DashboardWidget])
    case smalls([DashboardWidget])
    case wide(DashboardWidget)

    var widgets: [DashboardWidget] {
        switch self {
        case .bento(let big, let smalls): return [big] + smalls
        case .smalls(let smalls): return smalls
        case .wide(let widget): return [widget]
        }
    }

    var id: String { widgets.map(\.rawValue).joined(separator: "+") }
}

enum DashboardLayout {
    static let widgetsKey = "dashboardWidgets"
    /// Startaufbau (Joshi, 03.11.2026): Wochen-Quadrat mit Streak und Rekorden, darunter Kraftkurve und Quests.
    /// Alles andere fügt man selbst hinzu.
    static let defaultWidgets = "week,streak,records,strength,quests"
    /// Gespeicherter deutscher Übungsname für die Kraftkurve. Leer = häufigste Übung.
    static let strengthExerciseKey = "dashboardStrengthExercise"

    static func widgets(from raw: String) -> [DashboardWidget] {
        var result: [DashboardWidget] = []
        for part in raw.split(separator: ",") {
            if let widget = DashboardWidget(rawValue: String(part)), !result.contains(widget) {
                result.append(widget)
            }
        }
        return result
    }

    static func raw(_ widgets: [DashboardWidget]) -> String {
        widgets.map(\.rawValue).joined(separator: ",")
    }

    static func rows(_ widgets: [DashboardWidget]) -> [WidgetRow] {
        var rows: [WidgetRow] = []
        var index = 0
        while index < widgets.count {
            let widget = widgets[index]
            var next = index + 1
            switch widget.size {
            case .large:
                var smalls: [DashboardWidget] = []
                while next < widgets.count, widgets[next].size == .small, smalls.count < 2 {
                    smalls.append(widgets[next])
                    next += 1
                }
                rows.append(.bento(big: widget, smalls: smalls))
            case .small:
                var smalls = [widget]
                while next < widgets.count, widgets[next].size == .small, smalls.count < 3 {
                    smalls.append(widgets[next])
                    next += 1
                }
                rows.append(.smalls(smalls))
            case .wide:
                rows.append(.wide(widget))
            }
            index = next
        }
        return rows
    }
}
