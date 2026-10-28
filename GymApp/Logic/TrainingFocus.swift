//
//  TrainingFocus.swift
//
//  Fokus-Modus im Training, Stufe 1 (Joshi, 28.10.2026). Plan: https://claude.ai/artifact/VaMxkcP8ii7RU6d5knFEQs
//
//  iOS lässt keine App den Fokus selbst schalten und keine App ohne Apple-Freigabe andere Apps sperren.
//  Deshalb zwei Umwege über die Kurzbefehle-App, beide freiwillig und standardmäßig aus:
//  1. `FocusShortcut`: Beim Start eines Trainings ruft Rerack den Kurzbefehl „Rerack Fokus an“ auf, beim
//     Abschluss oder Verwerfen „Rerack Fokus aus“. Die Kurzbefehle legt der Nutzer einmal an.
//     Rückkehr in die App über `rerack://` (URL-Schema, muss in Xcode eingetragen sein).
//  2. `TrainingSession`: merkt sich, ob gerade ein Training läuft, damit die Kurzbefehl-Aktion
//     „Läuft ein Rerack-Training?“ (`RerackIntents.swift`) antworten kann. Damit leitet eine Automation
//     „Wenn Instagram geöffnet wird“ während des Trainings zurück zu Rerack.
//
//  Beides ist ein Stolperstein für die Gewohnheit, kein Schloss: Wer will, schaltet es ab.
//

import Foundation
import UIKit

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

/// Startet die Kurzbefehle „Rerack Fokus an“ / „Rerack Fokus aus“ über die Kurzbefehle-App.
enum FocusShortcut {
    /// Einstellung „Beim Training Fokus einschalten“. Standard aus.
    static let enabledKey = "focusDuringWorkout"

    /// Namen der Kurzbefehle. Benennt der Nutzer sie um, findet Rerack sie nicht mehr
    /// (die Kurzbefehle-App meldet dann einen Fehler, siehe `handle`).
    static let onName = "Rerack Fokus an"
    static let offName = "Rerack Fokus aus"

    /// Eigenes URL-Schema für die Rückkehr. Muss in Xcode unter Target → Info → URL Types stehen,
    /// sonst bleibt man nach dem Kurzbefehl in der Kurzbefehle-App.
    static let scheme = "rerack"

    static var isEnabled: Bool {
        UserDefaults.standard.bool(forKey: enabledKey)
    }

    /// Nur, wenn der Nutzer es eingeschaltet hat.
    static func runIfEnabled(on: Bool) {
        guard isEnabled else { return }
        run(on: on)
    }

    /// Startet den Kurzbefehl. Die Kurzbefehle-App blitzt dabei kurz auf und springt danach zurück.
    static func run(on: Bool) {
        guard let url = runURL(on: on) else { return }
        Task { @MainActor in
            UIApplication.shared.open(url)
        }
    }

    /// `shortcuts://x-callback-url/run-shortcut?name=…&x-success=rerack://fokus-an&x-error=rerack://fokus-fehler`
    static func runURL(on: Bool) -> URL? {
        var components = URLComponents()
        components.scheme = "shortcuts"
        components.host = "x-callback-url"
        components.path = "/run-shortcut"
        components.queryItems = [
            URLQueryItem(name: "name", value: on ? onName : offName),
            URLQueryItem(name: "x-success", value: "\(scheme)://\(on ? "fokus-an" : "fokus-aus")"),
            URLQueryItem(name: "x-cancel", value: "\(scheme)://fokus-abgebrochen"),
            URLQueryItem(name: "x-error", value: "\(scheme)://fokus-fehler?name=" + (on ? "an" : "aus"))
        ]
        return components.url
    }

    /// Kurzbefehle-App öffnen, z. B. zum Einrichten der Automation.
    static func openShortcutsApp() {
        guard let url = URL(string: "shortcuts://") else { return }
        Task { @MainActor in
            UIApplication.shared.open(url)
        }
    }

    enum Callback: Equatable {
        case turnedOn, turnedOff, cancelled
        /// Kurzbefehl nicht gefunden oder fehlgeschlagen. `message` kommt von der Kurzbefehle-App.
        case failed(shortcut: String, message: String?)
    }

    /// Wertet die Rückkehr aus der Kurzbefehle-App aus. `nil` = kein Fokus-Link.
    static func handle(_ url: URL) -> Callback? {
        guard url.scheme == scheme, let host = url.host else { return nil }
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        switch host {
        case "fokus-an": return .turnedOn
        case "fokus-aus": return .turnedOff
        case "fokus-abgebrochen": return .cancelled
        case "fokus-fehler":
            let which = items.first { $0.name == "name" }?.value == "aus" ? offName : onName
            // Die Kurzbefehle-App hängt `errorMessage` an. Gekürzt, damit ein langer Text das Fenster nicht sprengt.
            let message = items.first { $0.name == "errorMessage" }?.value.map { String($0.prefix(200)) }
            return .failed(shortcut: which, message: message)
        default: return nil
        }
    }
}
