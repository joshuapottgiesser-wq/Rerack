//
//  ActivityStore.swift
//
//  Speicher für alles außerhalb des Gym-Trainings (Wochen-Quests seit 27.10.2026, Joshi):
//  selbst eingetragene Cardio-Einheiten und erledigte Quests, die nicht aus dem Trainingsverlauf
//  stammen (Cardio, Schritte).
//
//  Bewusst eine eigene kleine JSON-Datei statt SwiftData: Dann muss die Datenbank für den Freundetest
//  nicht migriert werden (`SchemaV2`), und ein Fehler hier kann nie die Trainingsdaten treffen.
//  Liegt in Application Support, verlässt das iPhone nicht (Fair & privat).
//
//  Erledigte Quests werden gespeichert statt jedes Mal neu berechnet, weil Apple-Health-Daten sich
//  ändern oder fehlen können. Sonst würden XP rückwirkend springen. Eine erledigte Quest bleibt erledigt,
//  auch wenn ein Cardio-Eintrag danach gelöscht wird (wie bei dauerhaften Abzeichen).
//

import Foundation
import Observation

/// Eine selbst eingetragene Cardio-Einheit.
struct CardioEntry: Codable, Identifiable, Hashable {
    var id = UUID()
    var date: Date
    var minutes: Int
    /// `CardioKind.rawValue`
    var kind: String
}

/// Arten für den Cardio-Eintrag. Gespeichert wird der Rohwert, angezeigt der übersetzte Name.
enum CardioKind: String, CaseIterable, Identifiable {
    case running, cycling, swimming, rowing, elliptical, walking, other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .running: return L("Laufen", "Running")
        case .cycling: return L("Radfahren", "Cycling")
        case .swimming: return L("Schwimmen", "Swimming")
        case .rowing: return L("Rudern", "Rowing")
        case .elliptical: return L("Crosstrainer", "Elliptical")
        case .walking: return L("Zügig gehen", "Brisk walking")
        case .other: return L("Sonstiges", "Other")
        }
    }

    var symbol: String {
        switch self {
        case .running: return "figure.run"
        case .cycling: return "figure.outdoor.cycle"
        case .swimming: return "figure.pool.swim"
        case .rowing: return "figure.rower"
        case .elliptical: return "figure.elliptical"
        case .walking: return "figure.walk"
        case .other: return "heart.fill"
        }
    }
}

/// Ein laufender Cardio-Timer (aus dem Trainingsfenster gestartet). Wird gespeichert, damit er
/// Minimieren, Sperrbildschirm und einen Neustart der App übersteht. Die Zeit läuft über Datumswerte,
/// nicht über einen Zähler im Hintergrund.
struct RunningCardio: Codable, Hashable {
    /// `CardioKind.rawValue`
    var kind: String
    var startedAt: Date
    /// Gesetzt, solange pausiert ist.
    var pausedAt: Date?
    /// Summe aller abgeschlossenen Pausen in Sekunden.
    var pausedSeconds: Double = 0

    /// Reine Cardio-Zeit ohne Pausen.
    func elapsed(at now: Date = .now) -> TimeInterval {
        let end = pausedAt ?? now
        return max(0, end.timeIntervalSince(startedAt) - pausedSeconds)
    }
}

/// Eine erledigte Quest, die nicht aus dem Trainingsverlauf berechnet wird.
struct QuestCompletion: Codable, Hashable {
    /// `ActivityQuest.rawValue`
    var questID: String
    /// Montag der Kalenderwoche (Kalender aus `ProgressEngine.makeCalendar()`).
    var weekStart: Date
    /// Wann die Quest erledigt war. Bestimmt, an welcher Stelle im Verlauf die XP gutgeschrieben werden.
    var completedAt: Date
    /// XP zum Zeitpunkt des Erledigens. Ändert sich der Wert später, bleiben alte Abschlüsse gleich.
    var xp: Int
}

@MainActor
@Observable
final class ActivityStore {
    static let shared = ActivityStore()

    private(set) var cardio: [CardioEntry] = []
    private(set) var completions: [QuestCompletion] = []
    private(set) var runningCardio: RunningCardio?
    /// Wird bei jeder Änderung hochgezählt. `ProgressCache` rechnet XP neu, wenn sich die Zahl ändert.
    private(set) var version = 0

    private struct Payload: Codable {
        var cardio: [CardioEntry] = []
        var completions: [QuestCompletion] = []
        /// Optional, damit Dateien ohne dieses Feld (Stand 13:52) weiter lesbar sind.
        var runningCardio: RunningCardio?
    }

    private let fileURL: URL

    private init() {
        let base = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                 appropriateFor: nil, create: true))
            ?? FileManager.default.temporaryDirectory
        fileURL = base.appendingPathComponent("activity.json")
        load()
    }

    // MARK: Cardio

    func addCardio(date: Date, minutes: Int, kind: CardioKind) {
        let clamped = min(max(minutes, 1), 600)
        cardio.append(CardioEntry(date: date, minutes: clamped, kind: kind.rawValue))
        cardio.sort { $0.date > $1.date }
        changed()
    }

    func deleteCardio(_ entry: CardioEntry) {
        cardio.removeAll { $0.id == entry.id }
        changed()
    }

    func cardio(in interval: DateInterval) -> [CardioEntry] {
        cardio.filter { interval.contains($0.date) }
    }

    // MARK: Cardio-Timer

    func startCardio(kind: CardioKind) {
        runningCardio = RunningCardio(kind: kind.rawValue, startedAt: .now)
        changed()
    }

    func pauseCardio() {
        guard var running = runningCardio, running.pausedAt == nil else { return }
        running.pausedAt = .now
        runningCardio = running
        changed()
    }

    func resumeCardio() {
        guard var running = runningCardio, let pausedAt = running.pausedAt else { return }
        running.pausedSeconds += Date.now.timeIntervalSince(pausedAt)
        running.pausedAt = nil
        runningCardio = running
        changed()
    }

    /// Beendet den Timer und speichert die Einheit. Unter einer Minute wird nichts gespeichert.
    /// Gibt die gespeicherten Minuten zurück (0 = nichts gespeichert).
    @discardableResult
    func finishCardio() -> Int {
        guard let running = runningCardio else { return 0 }
        runningCardio = nil
        let minutes = Int((running.elapsed() / 60).rounded())
        if minutes >= 1 {
            cardio.append(CardioEntry(date: running.startedAt, minutes: min(minutes, 600),
                                      kind: running.kind))
            cardio.sort { $0.date > $1.date }
        }
        changed()
        return minutes >= 1 ? minutes : 0
    }

    func discardCardio() {
        guard runningCardio != nil else { return }
        runningCardio = nil
        changed()
    }

    // MARK: Quests

    func isCompleted(_ questID: String, weekStart: Date) -> Bool {
        completions.contains { $0.questID == questID && $0.weekStart == weekStart }
    }

    /// Wurde die Quest jemals erledigt, egal in welcher Woche? Für einmalige Startschritte.
    func hasCompleted(_ questID: String) -> Bool {
        completions.contains { $0.questID == questID }
    }

    /// Speichert eine erledigte Quest, höchstens einmal pro Woche.
    func complete(_ questID: String, weekStart: Date, at date: Date, xp: Int) {
        guard !isCompleted(questID, weekStart: weekStart) else { return }
        completions.append(QuestCompletion(questID: questID, weekStart: weekStart, completedAt: date, xp: xp))
        changed()
    }

    // MARK: Datei

    private func changed() {
        version += 1
        save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        do {
            let payload = try JSONDecoder().decode(Payload.self, from: data)
            cardio = payload.cardio.sorted { $0.date > $1.date }
            completions = payload.completions
            runningCardio = payload.runningCardio
        } catch {
            #if DEBUG
            print("ActivityStore: Datei nicht lesbar: \(error)")
            #endif
        }
    }

    private func save() {
        do {
            let data = try JSONEncoder().encode(Payload(cardio: cardio, completions: completions, runningCardio: runningCardio))
            try data.write(to: fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        } catch {
            #if DEBUG
            print("ActivityStore: Speichern fehlgeschlagen: \(error)")
            #endif
        }
    }
}
