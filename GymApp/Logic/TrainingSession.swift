//
//  TrainingSession.swift
//
//  Ablenkende Apps während des Trainings umleiten (Joshi, 28./29.10.2026).
//  iOS lässt keine App ohne Apple-Freigabe andere Apps sperren. Deshalb ein Umweg über die
//  Kurzbefehle-App: Der Nutzer legt eine Automation „Wenn Instagram geöffnet wird“ an, die mit der
//  Aktion „Läuft ein Rerack-Training?“ (`RerackIntents.swift`) fragt und im Training zu Rerack zurückspringt.
//  Diese Datei merkt sich dafür, ob gerade ein Training läuft.
//
//  Den Fokus „Training“ per Kurzbefehl gab es hier kurz (28.10.2026), Joshi hat ihn am 29.10.2026 wieder
//  rausgenommen: Die Umleitung ist das Bessere, und einen Fokus kann jeder selbst einschalten.
//  Ein Stolperstein für die Gewohnheit, kein Schloss: Wer will, schaltet die Automation ab.
//

import Foundation

/// Ob gerade ein Training läuft, als einfacher Wert in UserDefaults. Die Kurzbefehl-Aktion läuft ohne
/// Oberfläche und soll nicht erst die Datenbank öffnen müssen.
/// Quelle der Wahrheit bleibt die Datenbank (`Workout.finishedAt == nil`). `RootView` gleicht beides bei
/// jedem Start und jedem Öffnen ab (`sync`), damit ein vergessenes Zurücksetzen nicht hängen bleibt.
enum TrainingSession {
    private static let startedKey = "trainingStartedAt"
    private static let returnKey = "trainingReturnRequested"

    /// Sicherung: Ein Training, das länger als 4 Stunden „läuft“, zählt nicht mehr als laufend.
    /// Sonst würde ein vergessenes Training Instagram tagelang umleiten.
    static let maxDuration: TimeInterval = 4 * 3600

    static var isRunning: Bool {
        guard let started = UserDefaults.standard.object(forKey: startedKey) as? Date else { return false }
        return Date.now.timeIntervalSince(started) < maxDuration
    }

    /// Beginn des laufenden Trainings, für den Live-Status in der Crew.
    static var startedAt: Date? {
        guard isRunning else { return nil }
        return UserDefaults.standard.object(forKey: startedKey) as? Date
    }

    static func started(at date: Date) {
        UserDefaults.standard.set(date, forKey: startedKey)
    }

    static func ended() {
        UserDefaults.standard.removeObject(forKey: startedKey)
        UserDefaults.standard.removeObject(forKey: returnKey)
    }

    /// Abgleich mit der Datenbank: `startedAt` des laufenden Trainings oder `nil`.
    static func sync(runningSince start: Date?) {
        if let start {
            started(at: start)
        } else {
            UserDefaults.standard.removeObject(forKey: startedKey)
        }
    }

    /// Von der Kurzbefehl-Aktion „Zurück ins Rerack-Training“. Die App öffnet dann das laufende Training.
    /// Zusätzlich gespeichert, falls die App gerade erst startet und die Mitteilung zu früh käme.
    static func requestReturn() {
        UserDefaults.standard.set(true, forKey: returnKey)
        NotificationCenter.default.post(name: .rerackReturnToWorkout, object: nil)
    }

    /// Liefert einmal `true`, wenn eine Rückkehr angefragt wurde, und setzt die Anfrage zurück.
    static func consumeReturnRequest() -> Bool {
        let requested = UserDefaults.standard.bool(forKey: returnKey)
        if requested {
            UserDefaults.standard.removeObject(forKey: returnKey)
        }
        return requested
    }
}

extension Notification.Name {
    static let rerackReturnToWorkout = Notification.Name("rerackReturnToWorkout")
}
