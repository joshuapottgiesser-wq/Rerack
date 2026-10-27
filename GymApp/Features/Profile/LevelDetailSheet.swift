//
//  LevelDetailSheet.swift
//
//  Öffnet sich beim Antippen der Level-Karte im Tab „Erfolge“ (Joshi, 27.10.2026).
//  Zeigt Fortschritt im Level, Bestmarke, die nächsten Level und wofür es XP gibt.
//  Alle Zahlen kommen aus `ProgressEngine` und den Konstanten in `XP`, `QuestPool`, `ActivityQuest`.
//

import SwiftUI

struct LevelDetailSheet: View {
    let engine: ProgressEngine

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let level = engine.level
        let fraction = Double(level.into) / Double(max(level.needed, 1))

        NavigationStack {
            ZStack {
                GlowBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        // Ring mit aktuellem Level
                        VStack(spacing: 10) {
                            ZStack {
                                Circle()
                                    .stroke(Theme.track, lineWidth: 14)
                                Circle()
                                    .trim(from: 0, to: fraction)
                                    .stroke(Theme.violet, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                                    .rotationEffect(.degrees(-90))
                                VStack(spacing: 0) {
                                    Text("Level")
                                        .font(AppFont.label)
                                        .foregroundStyle(Theme.muted)
                                    Text("\(level.level)")
                                        .font(AppFont.number(56))
                                        .foregroundStyle(Theme.fg)
                                        .monospacedDigit()
                                }
                            }
                            .frame(width: 168, height: 168)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("Level \(level.level)")
                            .accessibilityValue(Fmt.percent(fraction))

                            Text(L("\(Fmt.int(level.into)) von \(Fmt.int(level.needed)) XP · noch \(Fmt.int(level.needed - level.into)) bis Level \(level.level + 1)",
                                   "\(Fmt.int(level.into)) of \(Fmt.int(level.needed)) XP · \(Fmt.int(level.needed - level.into)) to level \(level.level + 1)"))
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Theme.muted)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity)
                        .glassCard(padding: 20)

                        // Kennzahlen
                        HStack(spacing: 10) {
                            stat(value: Fmt.int(engine.totalXP), label: L("XP gesamt", "Total XP"), color: Theme.violet)
                            stat(value: "\(engine.bestLevel)", label: L("Bestmarke", "Best level"), color: Theme.gold)
                        }

                        if let comeback = engine.comeback {
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: "arrow.uturn.up")
                                    .foregroundStyle(Theme.goldInk)
                                    .accessibilityHidden(true)
                                Text(L("Comeback läuft: Bis du wieder Level \(comeback.bestLevel) erreichst, zählen alle XP doppelt.",
                                       "Comeback in progress: all XP count double until you're back at level \(comeback.bestLevel)."))
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(Theme.fg)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.goldSoft))
                        }

                        // Nächste Level
                        SectionTitle(title: L("Die nächsten Level", "Next levels"))
                            .padding(.top, 6)
                        VStack(spacing: 0) {
                            ForEach(1...3, id: \.self) { step in
                                let target = level.level + step
                                let xpToReach = XP.threshold(ofLevel: target) - engine.totalXP
                                HStack {
                                    Text("Level \(target)")
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundStyle(Theme.fg)
                                    Spacer()
                                    Text(L("noch \(Fmt.int(max(0, xpToReach))) XP", "\(Fmt.int(max(0, xpToReach))) XP to go"))
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(Theme.muted)
                                        .monospacedDigit()
                                }
                                .frame(minHeight: 44)
                                if step < 3 { Divider().overlay(Theme.track) }
                            }
                        }
                        .glassCard(padding: 12)

                        // XP-Quellen
                        SectionTitle(title: L("So bekommst du XP", "How you earn XP"))
                            .padding(.top, 6)
                        VStack(spacing: 0) {
                            sourceRow(xp: "+\(StarterStep.goal.xp)", text: L("je Startschritt (einmalig): Einführung, Wochenziel, Apple Health", "per starter step (once): intro, weekly goal, Apple Health"))
                            sourceRow(xp: "+\(XP.perWorkout)", text: L("Training ab \(XP.minSetsForWorkout) Sätzen, eins pro Tag", "Workout with \(XP.minSetsForWorkout)+ sets, one per day"))
                            sourceRow(xp: "+\(XP.perSet)", text: L("pro Satz, bis \(XP.maxSetsPerWorkout) pro Training", "per set, up to \(XP.maxSetsPerWorkout) per workout"))
                            sourceRow(xp: "+\(XP.weeklyGoal)", text: L("Wochenziel geschafft", "Weekly goal reached"))
                            sourceRow(xp: "+\(XP.perRecord)", text: L("pro Rekord, bis \(XP.maxRecordsPerWorkout) pro Training", "per record, up to \(XP.maxRecordsPerWorkout) per workout"))
                            sourceRow(xp: "+\(QuestPool.earlyStart.xp)", text: L("Quest: erstes Training bis Mittwoch", "Quest: first workout by Wednesday"))
                            sourceRow(xp: "+\(ActivityQuest.cardio.xp)", text: L("Quest: ", "Quest: ") + ActivityQuest.cardio.title)
                            sourceRow(xp: "+\(ActivityQuest.steps.xp)", text: L("Quest: ", "Quest: ") + ActivityQuest.steps.title, last: true)
                        }
                        .glassCard(padding: 12)

                        Text(L("Erscheinen zählt mehr als Gewicht. Nach einer Pause über 4 Wochen sinkt das Level ein wenig, dann zählen alle XP doppelt, bis du wieder auf deiner Bestmarke bist.",
                               "Showing up counts more than weight. After a break of over 4 weeks your level drops a little, then all XP count double until you're back at your best."))
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 4)
                    }
                    .padding(16)
                }
            }
            .navigationTitle(L("Dein Level", "Your level"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Fertig", "Done")) { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
    }

    private func stat(value: String, label: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(AppFont.number(30))
                .foregroundStyle(color)
                .monospacedDigit()
            Text(label)
                .font(AppFont.label)
                .foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: 14)
        .accessibilityElement(children: .combine)
    }

    private func sourceRow(xp: String, text: String, last: Bool = false) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(xp)
                    .font(AppFont.number(20))
                    .foregroundStyle(Theme.violet)
                    .monospacedDigit()
                    .frame(width: 52, alignment: .leading)
                Text(text)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.fg)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 10)
            .accessibilityElement(children: .combine)
            if !last { Divider().overlay(Theme.track) }
        }
    }
}
