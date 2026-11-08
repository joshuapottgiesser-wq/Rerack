//
//  Localization.swift
//
//  Zweisprachigkeit und Erscheinungsbild.
//  `L("Deutsch", "English")` liefert den Text in der gewählten App-Sprache. Gespeichert wird immer
//  der deutsche Name einer Übung oder Muskelgruppe, `Names.show(...)` übersetzt ihn nur für die Anzeige.
//

import Foundation
import SwiftUI

// MARK: - Sprache

/// App-Sprache. „System“ folgt der iPhone-Sprache (Deutsch, sonst Englisch).
enum AppLanguage: String, CaseIterable, Identifiable {
    case system, de, en

    var id: String { rawValue }

    static let storageKey = "appLanguage"

    static var current: AppLanguage {
        AppLanguage(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .system
    }

    /// Tatsächlich verwendete Sprache (system aufgelöst).
    var resolved: AppLanguage {
        switch self {
        case .de, .en:
            return self
        case .system:
            let preferred = Locale.preferredLanguages.first ?? "de"
            return preferred.hasPrefix("de") ? .de : .en
        }
    }

    static var isEnglish: Bool { current.resolved == .en }

    static var locale: Locale {
        switch current {
        case .system: return Locale.autoupdatingCurrent
        case .de: return Locale(identifier: "de_DE")
        case .en: return Locale(identifier: "en_US")
        }
    }

    var title: String {
        switch self {
        case .system: return L("System", "System")
        case .de: return "Deutsch"
        case .en: return "English"
        }
    }
}

/// Text in der aktuellen App-Sprache.
func L(_ german: String, _ english: String) -> String {
    AppLanguage.isEnglish ? english : german
}

// MARK: - Erscheinungsbild

enum AppAppearance: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    static let storageKey = "appAppearance"

    /// Ohne eigene Wahl startet die App dunkel (Joshi, 03.11.2026: Dark Mode als Standard, die Abzeichen
    /// und OLED-Schwarz wirken dort am besten). Hell und System bleiben in den Einstellungen wählbar.
    static let defaultValue = AppAppearance.dark

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    var title: String {
        switch self {
        case .system: return L("System", "System")
        case .light: return L("Hell", "Light")
        case .dark: return L("Dunkel", "Dark")
        }
    }

    var symbol: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }
}

// MARK: - Namen von Übungen, Muskeln, Geräten und Trainings

/// Gespeichert wird immer der deutsche Name, angezeigt in der App-Sprache.
enum Names {
    private static let english: [String: String] = [
        // Übungen
        "Bankdrücken": "Bench Press",
        "Schrägbankdrücken": "Incline Dumbbell Press",
        "Butterfly": "Chest Fly",
        "Dips": "Dips",
        "Klimmzüge": "Pull-ups",
        "Langhantelrudern": "Barbell Row",
        "Latzug": "Lat Pulldown",
        "T-Bar-Rudern": "T-Bar Row",
        "Face Pulls": "Face Pulls",
        "Kniebeuge": "Squat",
        "Beinpresse": "Leg Press",
        "Rumänisches Kreuzheben": "Romanian Deadlift",
        "Kreuzheben": "Deadlift",
        "Wadenheben": "Calf Raise",
        "Beinbeuger": "Leg Curl",
        "Beinstrecker": "Leg Extension",
        "Schulterdrücken": "Shoulder Press",
        "Seitheben": "Lateral Raise",
        "Bizepscurls": "Biceps Curl",
        "Scottcurls": "Preacher Curl",
        "Hammercurls": "Hammer Curl",
        "Trizepsdrücken": "Triceps Pushdown",
        "Trizepsstrecken über Kopf": "Overhead Triceps Extension",
        "Plank": "Plank",
        "Kabel-Crunches": "Cable Crunch",
        // Seit 08.11.2026
        "Kurzhantel-Bankdrücken": "Dumbbell Bench Press",
        "Schrägbankdrücken mit Langhantel": "Incline Barbell Bench Press",
        "Brustpresse": "Chest Press (Machine)",
        "Flys am Kabelzug": "Cable Fly",
        "Kurzhantel-Flys": "Dumbbell Fly",
        "Liegestütze": "Push-ups",
        "Kurzhantelrudern": "Dumbbell Row",
        "Rudern am Kabelzug": "Seated Cable Row",
        "Rudern an der Maschine": "Machine Row",
        "Klimmzüge im Untergriff": "Chin-ups",
        "Shrugs": "Barbell Shrug",
        "Hyperextensions": "Back Extension",
        "Frontkniebeuge": "Front Squat",
        "Hackenschmidt-Kniebeuge": "Hack Squat",
        "Bulgarische Kniebeuge": "Bulgarian Split Squat",
        "Ausfallschritte": "Lunges",
        "Goblet Squat": "Goblet Squat",
        "Hip Thrust": "Hip Thrust",
        "Sumo-Kreuzheben": "Sumo Deadlift",
        "Trap-Bar-Kreuzheben": "Trap Bar Deadlift",
        "Abduktoren-Maschine": "Hip Abduction (Machine)",
        "Adduktoren-Maschine": "Hip Adduction (Machine)",
        "Schulterdrücken mit Langhantel": "Overhead Press (Barbell)",
        "Schulterdrücken an der Maschine": "Shoulder Press (Machine)",
        "Arnold Press": "Arnold Press",
        "Seitheben am Kabelzug": "Cable Lateral Raise",
        "Reverse Butterfly": "Reverse Pec Deck",
        "Frontheben": "Front Raise",
        "Aufrechtes Rudern": "Upright Row",
        "Enges Bankdrücken": "Close-Grip Bench Press",
        "Langhantelcurls": "Barbell Curl",
        "Curls am Kabelzug": "Cable Curl",
        "Konzentrationscurls": "Concentration Curl",
        "Skullcrusher": "Skull Crusher",
        "Trizeps-Kickbacks": "Triceps Kickback",
        "Crunches": "Crunches",
        "Hängendes Beinheben": "Hanging Leg Raise",
        "Russian Twists": "Russian Twist",
        "Bauchroller": "Ab Wheel",
        // Muskelgruppen
        "Alle": "All",
        "Brust": "Chest",
        "Rücken": "Back",
        "Beine": "Legs",
        "Schultern": "Shoulders",
        "Arme": "Arms",
        "Rumpf": "Core",
        "Sonstiges": "Other",
        // Geräte
        "Langhantel": "Barbell",
        "Kurzhantel": "Dumbbell",
        "Maschine": "Machine",
        "Körpergewicht": "Bodyweight",
        "Kabelzug": "Cable",
        "Eigene Übung": "Custom exercise",
        // Trainings
        "Freies Training": "Free Workout",
        "Push": "Push",
        "Pull": "Pull",
        // Standard-Vorlagen seit 27.10.2026
        "Ganzkörper A": "Full Body A",
        "Ganzkörper B": "Full Body B",
        "Oberkörper": "Upper Body",
        "Unterkörper": "Lower Body"
    ]

    /// Anzeigename für einen gespeicherten (deutschen) Namen. Eigene Namen bleiben unverändert.
    static func show(_ stored: String) -> String {
        guard AppLanguage.isEnglish else { return stored }
        return english[stored] ?? stored
    }

    /// Englischer Name unabhängig von der App-Sprache, z. B. für den Abgleich mit Strong-Namen.
    static func englishName(_ stored: String) -> String {
        english[stored] ?? stored
    }

    /// Umkehrung von `show`: Tippt jemand in der englischen App „Free Workout“, wird wieder
    /// „Freies Training“ gespeichert. So bleibt der gespeicherte Name deutsch und wird weiter übersetzt
    /// (Q4 aus dem Code-Review). Eigene Namen bleiben unverändert.
    static func stored(_ shown: String) -> String {
        guard AppLanguage.isEnglish else { return shown }
        return english.first { $0.value == shown }?.key ?? shown
    }
}
