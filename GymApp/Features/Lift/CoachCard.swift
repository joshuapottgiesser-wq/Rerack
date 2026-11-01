//
//  CoachCard.swift
//
//  Coach-Karte im Lift-Fenster (Pro, Joshi 01.11.2026): „Heute 82,5 kg × 8“ mit einem Satz Begründung
//  und „Übernehmen“. Erscheint vor dem ersten Satz einer Übung, wenn es einen Verlauf gibt.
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
        guard let recent = ProgressCache.shared.recentSides(for: exercise), let last = recent.first else { return nil }
        return Coach.suggest(last: last, previous: recent.count > 1 ? recent[1] : [], step: step)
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
        s.weight > 0
            ? L("Heute \(Fmt.kg(s.weight)) kg × \(s.reps)", "Today \(Fmt.kg(s.weight)) kg × \(s.reps)")
            : L("Heute \(s.reps) Wiederholungen", "Today \(s.reps) reps")
    }

    private func card(_ s: CoachSuggestion) -> some View {
        let applied = abs(weight - s.weight) < 0.01 && reps == s.reps
        return HStack(alignment: .center, spacing: 12) {
            Image(systemName: s.kind == .increase ? "arrow.up.circle.fill" : "wand.and.stars")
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
                    Text(L("Mit Pro siehst du, was du heute heben solltest.", "With Pro you see what to lift today."))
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
