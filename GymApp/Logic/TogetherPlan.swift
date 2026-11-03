//
//  TogetherPlan.swift
//
//  Der gemeinsame Plan von Train Together und der Stand, den die iPhones austauschen. Nur reine Werte,
//  kein SharePlay und keine Datenbank, damit sich die Regeln später ohne iPhone testen lassen.
//
//  Der Plan muss auf allen iPhones gleich werden, auch wenn jemand ohne Netz etwas ändert. Deshalb gilt der
//  Stempel pro Übung statt für den ganzen Plan: Fügt einer offline Übung A hinzu und entfernt der andere
//  Übung B, bleiben beide Änderungen erhalten. Es gewinnt jeweils der höhere Stempel (Zähler, bei Gleichstand
//  die Kennung des iPhones). Entfernte Übungen bleiben als Eintrag stehen, sonst käme eine alte Kopie zurück.
//  Mit einem Python-Nachbau geprüft: 20.000 zufällige Abläufe, alle iPhones hatten danach denselben Plan.
//

import Foundation

/// Wer eine Übung im Plan zuletzt geändert hat. Der höhere Stempel gewinnt.
struct TogetherStamp: Codable, Hashable, Comparable {
    var clock: Int
    var replica: String

    static func < (lhs: TogetherStamp, rhs: TogetherStamp) -> Bool {
        (lhs.clock, lhs.replica) < (rhs.clock, rhs.replica)
    }
}

/// Eine Übung, wie sie im Plan steht. Der gespeicherte deutsche Name ist der Schlüssel,
/// damit beide iPhones dieselbe Übung meinen, auch bei unterschiedlicher App-Sprache.
struct TogetherExercise: Hashable {
    var name: String
    var muscle: String
}

struct TogetherPlan: Codable, Equatable {
    struct Entry: Codable, Equatable {
        var muscle: String
        var order: Int
        var removed: Bool
        var stamp: TogetherStamp
    }

    private(set) var entries: [String: Entry] = [:]

    /// Aktuelle Übungen in Planreihenfolge. Haben zwei dieselbe Position, entscheidet der Name,
    /// damit die Reihenfolge überall gleich ist.
    var live: [TogetherExercise] {
        entries
            .filter { !$0.value.removed }
            .sorted { ($0.value.order, $0.key) < ($1.value.order, $1.key) }
            .map { TogetherExercise(name: $0.key, muscle: $0.value.muscle) }
    }

    /// Der Plan kennt diese Übung, auch wenn sie entfernt wurde.
    func knows(_ name: String) -> Bool {
        entries[name] != nil
    }

    /// Übernimmt pro Übung den höheren Stempel. Gibt zurück, ob sich etwas geändert hat.
    @discardableResult
    mutating func merge(_ other: TogetherPlan) -> Bool {
        var changed = false
        for (name, entry) in other.entries {
            if let own = entries[name], entry.stamp <= own.stamp { continue }
            entries[name] = entry
            changed = true
        }
        return changed
    }

    /// Trägt den Stand des eigenen iPhones ein. Gibt zurück, ob sich etwas geändert hat.
    /// Stimmt die Reihenfolge schon, passiert nichts. So löst das Übernehmen fremder Änderungen kein neues Senden aus.
    @discardableResult
    mutating func applyLocal(_ exercises: [TogetherExercise], replica: String) -> Bool {
        let names = exercises.map(\.name)
        guard names != live.map(\.name) else { return false }
        let stamp = TogetherStamp(clock: (entries.values.map(\.stamp.clock).max() ?? 0) + 1, replica: replica)
        let kept = Set(names)
        for (name, entry) in entries where !entry.removed && !kept.contains(name) {
            entries[name] = Entry(muscle: entry.muscle, order: entry.order, removed: true, stamp: stamp)
        }
        for (index, exercise) in exercises.enumerated() {
            let own = entries[exercise.name]
            if own == nil || own?.removed == true || own?.order != index {
                entries[exercise.name] = Entry(muscle: exercise.muscle, order: index, removed: false, stamp: stamp)
            }
        }
        return true
    }
}

/// Was ein iPhone über sich mitteilt. Keine Gewichte, außer die Person schaltet „Gewichte zeigen“ ein.
struct TogetherStatus: Codable, Equatable {
    /// Selbst gewählter Name, leer = „Partner“. SharePlay kennt keine Namen.
    var name: String
    /// Übung im Lift-Fenster (gespeicherter Name), `nil` = in der Übersicht.
    var exercise: String?
    var doneSets: Int
    var totalSets: Int
    var restEnd: Date?
    /// Erledigte Sätze und Rekorde im ganzen Training, für den gemeinsamen Abschluss.
    var totalDoneSets: Int
    var records: Int
    /// Letzter abgehakter Satz. Daraus entsteht „Du bist dran“.
    var lastSetAt: Date?
    var lastSetExercise: String?
    /// Letzter Satz als Text, z. B. „80 kg × 8“. Nur mit „Gewichte zeigen“.
    var lastSet: String?
    var finished: Bool
    /// Nachrichten können in anderer Reihenfolge ankommen. Ältere Stände werden ignoriert.
    var sentAt: Date
}

/// Chat-Nachricht während Train Together (Joshi, 03.11.2026). Läuft nur über die SharePlay-Sitzung,
/// wird nirgends gespeichert und ist nach dem Training weg.
struct TogetherChatMessage: Codable, Identifiable, Equatable {
    let id: UUID
    var name: String
    var text: String
    var sentAt: Date
    /// Lokal gesetzt, nie übertragen ausgewertet: eigene Nachricht.
    var mine: Bool = false
}

/// Eine andere Person in der Sitzung.
struct TogetherPartner: Identifiable, Equatable {
    let id: UUID
    var status: TogetherStatus?
    var connected: Bool

    var name: String {
        let name = status?.name ?? ""
        return name.isEmpty ? L("Partner", "Partner") : name
    }
}
