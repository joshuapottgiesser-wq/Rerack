//
//  Personalization.swift
//
//  Persönliche Einstellungen (Joshi, 02.11.2026): Name und Aufbau des Heute-Tabs.
//  Alles liegt in UserDefaults und bleibt auf dem iPhone, es ist keine Datenbank-Migration nötig.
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

/// Wählbare kleine Quadrate neben dem Wochen-Quadrat.
enum DashboardSmallTile: String, CaseIterable, Identifiable {
    case streak, records, averageWorkouts, volume, sets, trainingDays

    var id: String { rawValue }

    var title: String {
        switch self {
        case .streak: return L("Streak", "Streak")
        case .records: return L("Rekorde diese Woche", "Records this week")
        case .averageWorkouts: return L("Ø Trainings pro Woche", "Avg. workouts per week")
        case .volume: return L("Volumen diese Woche", "Volume this week")
        case .sets: return L("Sätze diese Woche", "Sets this week")
        case .trainingDays: return L("Trainingstage im Monat", "Training days this month")
        }
    }
}

/// Wählbare breite Karten unter dem Raster.
enum DashboardCard: String, CaseIterable, Identifiable {
    case strength, volume, calendar, muscles, quests

    var id: String { rawValue }

    var title: String {
        switch self {
        case .strength: return L("Kraftkurve", "Strength curve")
        case .volume: return L("Volumen", "Volume")
        case .calendar: return L("Trainingskalender", "Training calendar")
        case .muscles: return L("Muskelbalance", "Muscle balance")
        case .quests: return L("Wochen-Quests", "Weekly quests")
        }
    }

    var symbol: String {
        switch self {
        case .strength: return "chart.line.uptrend.xyaxis"
        case .volume: return "scalemass.fill"
        case .calendar: return "calendar"
        case .muscles: return "figure.strengthtraining.traditional"
        case .quests: return "flag.fill"
        }
    }
}

/// Aufbau des Heute-Tabs als Text in UserDefaults, z. B. „strength,quests“.
/// Die Standardwerte ergeben genau das Raster B1, wie es ohne eigene Auswahl immer aussah.
enum DashboardLayout {
    static let smallTilesKey = "dashboardSmallTiles"
    static let cardsKey = "dashboardCards"
    /// Gespeicherter deutscher Übungsname für die Kraftkurve. Leer = häufigste Übung.
    static let strengthExerciseKey = "dashboardStrengthExercise"

    static let defaultSmallTiles = "streak,records"
    static let defaultCards = "strength,quests"

    /// Immer genau zwei verschiedene Kacheln, auch wenn der gespeicherte Text unvollständig ist.
    static func smallTiles(from raw: String) -> [DashboardSmallTile] {
        var tiles = parse(raw, as: DashboardSmallTile.self)
        for tile in DashboardSmallTile.allCases where tiles.count < 2 && !tiles.contains(tile) {
            tiles.append(tile)
        }
        return Array(tiles.prefix(2))
    }

    /// Sichtbare Karten in ihrer Reihenfolge. Leer ist erlaubt.
    static func cards(from raw: String) -> [DashboardCard] {
        parse(raw, as: DashboardCard.self)
    }

    static func raw<Item: RawRepresentable>(_ items: [Item]) -> String where Item.RawValue == String {
        items.map(\.rawValue).joined(separator: ",")
    }

    private static func parse<Item: RawRepresentable & Equatable>(_ raw: String, as type: Item.Type) -> [Item] where Item.RawValue == String {
        var result: [Item] = []
        for part in raw.split(separator: ",") {
            if let item = Item(rawValue: String(part)), !result.contains(item) {
                result.append(item)
            }
        }
        return result
    }
}
