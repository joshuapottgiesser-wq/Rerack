//
//  StarterSteps.swift
//
//  Startschritte für neue Nutzer (Joshi, 27.10.2026): Niemand soll bei Level 1 mit 0 XP und leeren
//  Karten anfangen. Schon die ersten echten Schritte zählen als Fortschritt („Endowed Progress Effect“,
//  Nunes & Drèze 2006). Bewusst nur echte Schritte, kein geschenkter Fortschritt.
//
//  Die XP werden wie Cardio- und Schritte-Quests in `ActivityStore` gespeichert und von `XPLedger`
//  gutgeschrieben. Jeder Startschritt zählt nur ein einziges Mal, auch wenn die Einführung über die
//  Einstellungen noch einmal geöffnet wird.
//

import Foundation

enum StarterStep: String, CaseIterable, Identifiable {
    /// Wochenziel im Startbildschirm festgelegt.
    case goal = "start-goal"
    /// Startbildschirm abgeschlossen. Schaltet das Abzeichen „Angekommen“ frei.
    case intro = "start-intro"
    /// Apple Health verbunden (optional).
    case health = "start-health"
    /// Erstes Training abgeschlossen. Bringt keine Extra-XP, das Training selbst gibt schon welche.
    case firstWorkout = "start-first-workout"

    var id: String { rawValue }

    /// Zusammen 150 XP, knapp ein Fünftel von Level 1 (800 XP). Der Balken ist danach sichtbar gefüllt.
    var xp: Int {
        switch self {
        case .goal, .intro, .health: return 50
        case .firstWorkout: return 0
        }
    }

    var title: String {
        switch self {
        case .goal: return L("Wochenziel festgelegt", "Weekly goal set")
        case .intro: return L("Einführung geschafft", "Intro done")
        case .health: return L("Apple Health verbunden", "Apple Health connected")
        case .firstWorkout: return L("Erstes Training", "First workout")
        }
    }

    /// Schritte, die die App selbst abhakt, wenn sie passieren.
    @MainActor
    var isDone: Bool {
        ActivityStore.shared.hasCompleted(rawValue)
    }

    /// Hakt den Schritt ab. Gibt `true` zurück, wenn er neu ist (dann gab es gerade XP).
    @MainActor
    @discardableResult
    func complete(now: Date = .now) -> Bool {
        let store = ActivityStore.shared
        guard !store.hasCompleted(rawValue) else { return false }
        let calendar = ProgressEngine.makeCalendar()
        let week = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        store.complete(rawValue, weekStart: week, at: now, xp: xp)
        return true
    }

    /// Abzeichen „Angekommen“: freigeschaltet mit dem Abschluss der Einführung.
    @MainActor
    static var arrivedBadgeUnlocked: Bool {
        StarterStep.intro.isDone
    }
}
