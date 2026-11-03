//
//  CountUpNumber.swift
//
//  Zahl, die vom zuletzt gesehenen Wert zum neuen hochzählt (Joshi, 03.11.2026). Nach einem Training laufen
//  z. B. „2 → 3 Trainings“ hoch, ist nichts neu, bleibt sie still. Der zuletzt gesehene Wert liegt pro `key`
//  in UserDefaults. Mit „Bewegung reduzieren“ steht sofort der neue Wert da.
//

import SwiftUI

struct CountUpNumber: View {
    let value: Double
    /// Eindeutig pro Kennzahl und Zeitraum, z. B. „sets-2026-11-02“, damit eine neue Woche nicht herunterzählt.
    let key: String
    let format: (Double) -> String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Double

    private static let storageKey = "dashboardSeenValues"

    init(value: Double, key: String, format: @escaping (Double) -> String) {
        self.value = value
        self.key = key
        self.format = format
        let seen = UserDefaults.standard.dictionary(forKey: Self.storageKey) as? [String: Double]
        _shown = State(initialValue: seen?[key] ?? 0)
    }

    var body: some View {
        CountingText(value: shown, format: format)
            .onAppear { count(to: value) }
            .onChange(of: value) { _, new in count(to: new) }
    }

    private func count(to target: Double) {
        if reduceMotion || shown == target {
            shown = target
        } else {
            withAnimation(.easeOut(duration: 0.7)) { shown = target }
        }
        var seen = UserDefaults.standard.dictionary(forKey: Self.storageKey) as? [String: Double] ?? [:]
        // Nur aktuelle Schlüssel behalten, sonst wächst das Verzeichnis mit jeder Woche.
        if seen.count > 40 { seen = [:] }
        seen[key] = target
        UserDefaults.standard.set(seen, forKey: Self.storageKey)
    }
}

/// Zeichnet den Zwischenwert in jedem Bild der Animation neu.
private struct CountingText: View, Animatable {
    var value: Double
    let format: (Double) -> String

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text(format(value))
    }
}
