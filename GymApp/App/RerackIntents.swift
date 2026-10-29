//
//  RerackIntents.swift
//
//  Aktionen für die Kurzbefehle-App (Joshi, 28.10.2026). Erscheinen dort automatisch unter „Rerack“,
//  sobald die App einmal gestartet wurde. Gedacht für die Umleitung ablenkender Apps (`TrainingSession.swift`):
//  Automation „Wenn Instagram geöffnet wird“ → „Is a Rerack Workout Running?“ → wenn ja →
//  „Return to Rerack Workout“.
//
//  Titel nur auf Englisch (Joshi, 29.10.2026: lieber nur Englisch als nur Deutsch). `L(...)` geht hier nicht:
//  Die Kurzbefehle-App liest die Titel beim Bauen aus und richtet sich nach der iPhone-Sprache, nicht nach der
//  Sprach-Einstellung in Rerack. Zweisprachig ginge nur mit einem String-Katalog (Localizable.xcstrings).
//  Bestehende Automationen laufen nach dem Umbenennen weiter: iOS erkennt die Aktion am Typnamen, nicht am Titel.
//

import AppIntents

/// Gibt zurück, ob gerade ein Training läuft. Öffnet die App nicht.
struct IsWorkoutRunningIntent: AppIntent {
    static let title: LocalizedStringResource = "Is a Rerack Workout Running?"
    static let description: IntentDescription? = IntentDescription(
        "Returns Yes while a workout is running in Rerack (up to 4 hours). For example, use it in an automation that sends Instagram back to Rerack during a workout."
    )

    func perform() async throws -> some IntentResult & ReturnsValue<Bool> {
        .result(value: TrainingSession.isRunning)
    }
}

/// Öffnet Rerack direkt im laufenden Training. Läuft keins, öffnet sich nur die App.
struct ReturnToWorkoutIntent: AppIntent {
    static let title: LocalizedStringResource = "Return to Rerack Workout"
    static let description: IntentDescription? = IntentDescription("Opens Rerack at the running workout.")
    /// Ab iOS 26 als veraltet markiert (Nachfolger `supportedModes`, gibt es erst ab iOS 26).
    /// Für iOS 17–25 weiter nötig. Xcode zeigt dafür eine Warnung, keinen Fehler.
    static var openAppWhenRun: Bool { true }

    @MainActor
    func perform() async throws -> some IntentResult {
        TrainingSession.requestReturn()
        return .result()
    }
}
