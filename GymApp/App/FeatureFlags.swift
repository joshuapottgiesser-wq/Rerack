//
//  FeatureFlags.swift
//
//  Schalter für Funktionen, die nur zeitweise sichtbar sein sollen.
//

import Foundation

enum FeatureFlags {
    /// Tab „Community“ als Vorschau („Bald“) für den Freundetest über TestFlight (Joshi, 27.10.2026).
    /// **Vor dem App-Store-Start auf `false` setzen** oder durch die echte Community ersetzen,
    /// weil Apple Platzhalter-Funktionen im App Store ablehnen kann.
    static let communityTeaser = true

    /// Karten im laufenden Training als feste Fläche statt Liquid Glass (Joshi, 29.10.2026: Training wirkte
    /// nicht ganz flüssig). Glas auf vielen Inhaltskarten ist teuer beim Scrollen, Wischen und bei Animationen.
    /// Zum Vergleichen auf `false` setzen. Gilt nur im Trainingsfenster, Dashboard und Tabs bleiben Glas.
    static let solidWorkoutCards = true
}
