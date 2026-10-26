//
//  WeightInput.swift
//
//  Eingabe-Bausteine des Lift-Fensters: Schrittweite je Gerät, die − / + Knöpfe mit
//  Gedrückthalten und das kleine Fenster zum direkten Eintippen einer Zahl.
//

import SwiftUI
import UIKit

// MARK: - Schrittweite je Gerät

enum WeightStep {
    static let fineStepsKey = "fineWeightSteps"

    /// Schrittweite für − / + passend zum Gerät. Mit „Feine Schritte“ immer 1,25 kg.
    static func step(equipment: String?, fine: Bool) -> Double {
        if fine { return 1.25 }
        switch equipment {
        case "Langhantel": return 2.5
        case "Kurzhantel": return 2
        case "Maschine", "Kabelzug": return 5
        case "Körpergewicht": return 1.25
        default: return 2.5
        }
    }
}

// MARK: - − / + Knopf mit Gedrückthalten

/// Ein Tipp = ein Schritt. Gedrückt halten = erst langsam, dann schnell weiterzählen, mit leichtem Ticken.
///
/// Baut auf einem echten `Button` auf. Vorher lief das über eine eigene Wisch-Geste, die innerhalb der
/// ScrollView mit dem Scrollen konkurrierte: Kurze Tipps gingen manchmal verloren, wenn der Finger sich
/// minimal bewegte. Ein `Button` löst das wie überall in iOS (Joshi, 26.10.2026: „Eingabe wird nicht registriert“).
struct RepeatStepButton: View {
    let symbol: String
    let accessibilityText: String
    let action: () -> Void

    @State private var repeatTask: Task<Void, Never>?
    /// Gesetzt, sobald Gedrückthalten mitzählt. Dann zählt das Loslassen nicht noch einen Schritt extra.
    @State private var didRepeat = false

    var body: some View {
        Button {
            if didRepeat {
                didRepeat = false
            } else {
                action()
            }
        } label: {
            Text(symbol)
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Theme.fg)
                .frame(maxWidth: .infinity, minHeight: 46)
        }
        .buttonStyle(RepeatStepButtonStyle(onPressChange: pressChanged))
        .onDisappear { stopRepeat() }
        .accessibilityLabel(accessibilityText)
    }

    private func pressChanged(_ pressed: Bool) {
        if pressed {
            // Sofort spürbare Rückmeldung beim Berühren, der Schritt selbst kommt beim Loslassen.
            Haptics.tap()
            didRepeat = false
            startRepeat()
        } else {
            stopRepeat()
        }
    }

    // Nach 450 ms Gedrückthalten zählt es weiter: erst alle 140 ms, ab dem 8. Schritt alle 65 ms.
    private func startRepeat() {
        repeatTask?.cancel()
        repeatTask = Task { @MainActor in
            // Kurz warten, damit ein normaler Tipp nur einen Schritt macht.
            try? await Task.sleep(nanoseconds: 450_000_000)
            guard !Task.isCancelled else { return }
            didRepeat = true
            var interval: UInt64 = 140_000_000
            var count = 0
            while !Task.isCancelled {
                action()
                Haptics.tick()
                count += 1
                if count == 8 { interval = 65_000_000 }
                try? await Task.sleep(nanoseconds: interval)
            }
        }
    }

    private func stopRepeat() {
        repeatTask?.cancel()
        repeatTask = nil
    }
}

/// 3D-Optik der − / + Knöpfe. Meldet Drücken und Loslassen, damit Gedrückthalten weiterzählen kann.
private struct RepeatStepButtonStyle: ButtonStyle {
    let onPressChange: (Bool) -> Void

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 15, style: .continuous)
        let pressed = configuration.isPressed
        configuration.label
            .background(shape.fill(Theme.solid))
            .background(shape.fill(Theme.solidEdge).offset(y: pressed ? 0 : 3))
            .offset(y: pressed ? 3 : 0)
            .padding(.bottom, 3)
            .animation(.spring(response: 0.12, dampingFraction: 0.7), value: pressed)
            .contentShape(Rectangle())
            .onChange(of: pressed) { _, isPressed in
                onPressChange(isPressed)
            }
    }
}

// MARK: - Ziffernblock

/// Kleines Fenster zum direkten Eintippen von Gewicht oder Wiederholungen.
struct NumberEntrySheet: View {
    let title: String
    let unit: String
    let initialValue: String
    let allowsDecimal: Bool
    let onCommit: (Double) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @FocusState private var focused: Bool

    private var parsed: Double? {
        let normalized = text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
        guard let value = Double(normalized), value.isFinite else { return nil }
        return value
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    TextField("0", text: $text)
                        .keyboardType(allowsDecimal ? .decimalPad : .numberPad)
                        .font(AppFont.number(64))
                        .foregroundStyle(Theme.fg)
                        .multilineTextAlignment(.center)
                        .focused($focused)
                        .fixedSize()
                        .onChange(of: text) { _, new in
                            if new.count > 6 { text = String(new.prefix(6)) }
                        }
                    Text(unit)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 8)

                Button(L("Übernehmen", "Apply")) {
                    commit()
                }
                .buttonStyle(ChunkyButtonStyle())
                .disabled(parsed == nil)
                .opacity(parsed == nil ? 0.45 : 1)
                .padding(.horizontal, 16)

                Spacer(minLength: 0)
            }
            .background(Theme.bg)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Abbrechen", "Cancel")) { dismiss() }
                }
            }
            .onAppear {
                text = initialValue
                focused = true
            }
        }
        .presentationDetents([.height(260)])
    }

    private func commit() {
        guard let value = parsed else { return }
        Haptics.tap()
        onCommit(value)
        dismiss()
    }
}

extension Haptics {
    /// Ganz leichtes Ticken beim schnellen Hochzählen.
    static func tick() {
        UISelectionFeedbackGenerator().selectionChanged()
    }
}
