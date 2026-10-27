//
//  ExerciseNoteStore.swift
//
//  Notiz pro Übung, z. B. wie die Maschine eingestellt ist („Sitz 4, Lehne 2“) (Joshi, 27.10.2026).
//  Gilt für die Übung, nicht für ein einzelnes Training: Die Notiz erscheint jedes Mal wieder im
//  Lift-Fenster. Schlüssel ist der gespeicherte (deutsche) Übungsname, wie überall in der App.
//
//  Bewusst eine eigene kleine JSON-Datei statt eines neuen Felds an `Exercise`: Dann ist vor dem
//  Freundetest keine Datenbank-Migration (`SchemaV2`) nötig. Beim nächsten Schema-Wechsel kann die
//  Notiz ins Datenmodell wandern. Bleibt auf dem iPhone, ist nicht im CSV-Export.
//

import Foundation
import Observation

@MainActor
@Observable
final class ExerciseNoteStore {
    static let shared = ExerciseNoteStore()

    /// Höchstlänge einer Notiz in Zeichen.
    static let maxLength = 200

    private(set) var notes: [String: String] = [:]

    private let fileURL: URL

    private init() {
        let base = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                 appropriateFor: nil, create: true))
            ?? FileManager.default.temporaryDirectory
        fileURL = base.appendingPathComponent("exercise-notes.json")
        load()
    }

    func note(for exercise: String) -> String? {
        notes[exercise]
    }

    /// Speichert die Notiz. Leerer Text löscht sie.
    func setNote(_ text: String, for exercise: String) {
        let trimmed = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxLength))
        if trimmed.isEmpty {
            notes[exercise] = nil
        } else {
            notes[exercise] = trimmed
        }
        save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        notes = (try? JSONDecoder().decode([String: String].self, from: data)) ?? [:]
    }

    private func save() {
        do {
            let data = try JSONEncoder().encode(notes)
            try data.write(to: fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        } catch {
            #if DEBUG
            print("ExerciseNoteStore: Speichern fehlgeschlagen: \(error)")
            #endif
        }
    }
}
