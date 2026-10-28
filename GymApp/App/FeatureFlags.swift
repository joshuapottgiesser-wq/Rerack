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

    /// iCloud-Link zu den fertigen Kurzbefehlen „Rerack Fokus an“ und „Rerack Fokus aus“ (Fokus-Modus).
    /// Joshi baut sie einmal auf seinem iPhone und teilt sie per „Link kopieren“. Solange `nil`, zeigt
    /// die Einrichtung eine Anleitung zum Selberbauen.
    static let focusShortcutsLink: URL? = nil
}
