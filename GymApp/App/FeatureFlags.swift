//
//  FeatureFlags.swift
//
//  Schalter für Funktionen, die nur zeitweise sichtbar sein sollen.
//

import Foundation

enum FeatureFlags {
    /// „Bald“-Karte (Challenges für alle) im Tab „Community“ (Joshi, 27.10.2026). Der Tab selbst bleibt seit
    /// 02.11.2026 immer sichtbar, weil Train Together und Crews darin echt sind.
    /// **Vor dem App-Store-Start auf `false` setzen** oder durch die echten Funktionen ersetzen,
    /// weil Apple Platzhalter-Funktionen im App Store ablehnen kann.
    static let communityTeaser = true

    /// Karten im laufenden Training als feste Fläche statt Liquid Glass (Joshi, 29.10.2026: Training wirkte
    /// nicht ganz flüssig). Glas auf vielen Inhaltskarten ist teuer beim Scrollen, Wischen und bei Animationen.
    /// Zum Vergleichen auf `false` setzen. Gilt nur im Trainingsfenster. Überall sonst sind feste Karten seit 02.11.2026 der Standard (`solidCards`).
    static let solidWorkoutCards = true

    /// Rerack Pro (Joshi, 01.11.2026: Start kostenlos, Pro später). Solange `false`, ist jede Pro-Funktion frei
    /// und die Paywall erscheint nie, auch nicht in TestFlight. **Erst einschalten, wenn** die Produkte in App Store
    /// Connect angelegt sind, der Vertrag für kostenpflichtige Apps läuft und `ProStore.privacyPolicyURL` gesetzt ist.
    /// Konzept: https://claude.ai/artifact/FmnxwepHNFcPJpC3EzsPYu
    static let proPaywall = false
}
