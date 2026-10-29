//
//  RerackIntents.swift
//
//  Aktionen für die Kurzbefehle-App (Joshi, 28.10.2026). Erscheinen dort automatisch unter „Rerack“,
//  sobald die App einmal gestartet wurde. Gedacht für die Umleitung ablenkender Apps (`TrainingSession.swift`):
//  Automation „Wenn Instagram geöffnet wird“ → „Läuft ein Rerack-Training?“ → wenn ja →
//  „Zurück ins Rerack-Training“.
//
//  Titel nur auf Deutsch: `L(...)` geht hier nicht, die Titel sind feste Texte, die Xcode beim Bauen ausliest.
//  Für Englisch bräuchte es einen String-Katalog (später).
//

import AppIntents

/// Gibt zurück, ob gerade ein Training läuft. Öffnet die App nicht.
struct IsWorkoutRunningIntent: AppIntent {
    static let title: LocalizedStringResource = "Läuft ein Rerack-Training?"
    static let description: IntentDescription? = IntentDescription(
        "Gibt „Ja“ zurück, solange in Rerack ein Training läuft (höchstens 4 Stunden). Zum Beispiel für eine Automation, die Instagram während des Trainings zurück zu Rerack schickt."
    )

    func perform() async throws -> some IntentResult & ReturnsValue<Bool> {
        .result(value: TrainingSession.isRunning)
    }
}

/// Öffnet Rerack direkt im laufenden Training. Läuft keins, öffnet sich nur die App.
struct ReturnToWorkoutIntent: AppIntent {
    static let title: LocalizedStringResource = "Zurück ins Rerack-Training"
    static let description: IntentDescription? = IntentDescription("Öffnet Rerack beim laufenden Training.")
    /// Ab iOS 26 als veraltet markiert (Nachfolger `supportedModes`, gibt es erst ab iOS 26).
    /// Für iOS 17–25 weiter nötig. Xcode zeigt dafür eine Warnung, keinen Fehler.
    static var openAppWhenRun: Bool { true }

    @MainActor
    func perform() async throws -> some IntentResult {
        TrainingSession.requestReturn()
        return .result()
    }
}
