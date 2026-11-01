//
//  CoachCard.swift
//
//  Coach-Karte im Lift-Fenster (Pro, Joshi 01.11.2026): z. B. „Heute 85 kg“ mit Begründung und „Übernehmen“.
//  Erscheint nur vor dem ersten Satz und nur, wenn der Coach etwas zu sagen hat (Steigern, Plateau,
//  zurück nach dem leichten Training). Läuft das Training normal, bleibt sie weg.
//  Eigene Ansicht, damit der Vorschlag nicht bei jedem Tippen auf − / + neu gesucht wird: Das Verzeichnis
//  der letzten Einheiten liegt im `ProgressCache`, hier wird nur noch gerechnet.
//  Solange `FeatureFlags.proPaywall` aus ist, sieht jeder den Vorschlag.
//

import SwiftUI

struct CoachCard: View {
    let exercise: String
    let step: Double
    /// Aktuell eingestellte Werte, um „übernommen“ zu erkennen.
    let weight: Double
    let reps: Int
    var onApply: (CoachSuggestion) -> Void
    var onLocked: () -> Void

    private var suggestion: CoachSuggestion? {
        guard let sessions = ProgressCache.shared.recentSessions(for: exercise) else { return nil }
        return Coach.suggest(sessions: sessions, step: step)
    }

    var body: some View {
        if let suggestion {
            if ProStore.shared.isUnlocked(.coach) {
                card(suggestion)
            } else {
                locked
            }
        }
    }

    private func headline(_ s: CoachSuggestion) -> String {
        let kg = Fmt.kg(s.weight)
        switch s.kind {
        case .increase:
            return L("Heute \(kg) kg", "Today \(kg) kg")
        case .deload:
            return L("Leichter Tag: \(kg) kg", "Light day: \(kg) kg")
        case .returnAfterDeload:
            let reps = s.reps.map { " × \($0)" } ?? ""
            return L("Zurück auf \(kg) kg\(reps)", "Back to \(kg) kg\(reps)")
        }
    }

    private func symbol(_ kind: CoachSuggestion.Kind) -> String {
        switch kind {
        case .increase: return "arrow.up.circle.fill"
        case .deload: return "arrow.down.circle.fill"
        case .returnAfterDeload: return "arrow.uturn.up.circle.fill"
        }
    }

    private func card(_ s: CoachSuggestion) -> some View {
        let applied = abs(weight - s.weight) < 0.01 && (s.reps == nil || reps == s.reps)
        return HStack(alignment: .center, spacing: 12) {
            Image(systemName: symbol(s.kind))
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Theme.violet)
                .frame(width: 40, height: 40)
                .background(Circle().fill(Theme.violetSoft))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(L("Coach", "Coach"))
                    .font(AppFont.label)
                    .foregroundStyle(Theme.violet)
                Text(headline(s))
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundStyle(Theme.fg)
                    .monospacedDigit()
                Text(s.reason)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            if applied {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Theme.good)
                    .frame(width: 44, height: 44)
                    .accessibilityLabel(L("Übernommen", "Applied"))
            } else {
                Button {
                    Haptics.tap()
                    onApply(s)
                } label: {
                    Text(L("Übernehmen", "Apply"))
                        .font(.system(size: 14, weight: .heavy))
                        .foregroundStyle(Theme.violet)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .background(Capsule().fill(Theme.violetSoft))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("Vorschlag übernehmen: \(headline(s))", "Apply suggestion: \(headline(s))"))
            }
        }
        .glassCard(padding: 14)
        .accessibilityElement(children: .contain)
    }

    private var locked: some View {
        Button {
            onLocked()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "wand.and.stars")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Theme.violet)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Theme.violetSoft))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("Coach: Vorschlag für heute", "Coach: today's suggestion"))
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundStyle(Theme.fg)
                    Text(L("Der Coach hat einen Vorschlag für diese Übung.", "The coach has a suggestion for this exercise."))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 4)
                Image(systemName: "lock.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Theme.muted)
            }
            .glassCard(padding: 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
