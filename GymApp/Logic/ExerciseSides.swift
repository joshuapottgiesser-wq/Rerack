//
//  ExerciseSides.swift
//
//  Welche Übungen mit getrennten Seiten getrackt werden (Joshi, 28.10.2026), z. B. einarmiges Rudern
//  oder Bulgarian Split Squats. Pro Übung wählbar im „…“-Menü des Lift-Fensters.
//  Schlüssel ist der gespeicherte (deutsche) Übungsname, wie bei den Notizen.
//
//  Liegt in UserDefaults, nicht in SwiftData: Es ist eine Einstellung, keine Trainingsdaten. Was in
//  einem Training wirklich getrennt war, steht an den Sätzen selbst (`SetEntry.rightReps`), auch im
//  Verlauf und im CSV-Export. Geht diese Einstellung verloren, bleibt der Verlauf also vollständig.
//

import Foundation

enum ExerciseSides {
    private static let key = "splitSideExercises"

    static func isSplit(_ name: String) -> Bool {
        names.contains(name)
    }

    static func set(_ name: String, split: Bool) {
        var current = names
        if split {
            current.insert(name)
        } else {
            current.remove(name)
        }
        UserDefaults.standard.set(current.sorted(), forKey: key)
    }

    private static var names: Set<String> {
        Set(UserDefaults.standard.stringArray(forKey: key) ?? [])
    }
}
