//
//  WorkoutSummaryView.swift
//
//  Abschluss-Bildschirm nach dem Training: XP zählen hoch, Level-Fortschritt, Rekorde, Streak
//  und bei Muscle Memory die Comeback-Aufschlüsselung (Variante D).
//  Neu freigeschaltete Abzeichen ploppen nach dem XP-Hochzählen als Karte auf (`BadgeUnlockView`, 04.11.2026);
//  Antippen schließt, der Abschluss bleibt darunter unverändert.
//

import SwiftUI

/// Abschluss-Bildschirm: XP zählen hoch, Level, Rekorde, Streak.
struct WorkoutSummaryView: View {
    let summary: WorkoutSummary
    var onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = 0
    /// XP fertig hochgezählt: Erst dann kommt das Abzeichen-Pop-up, sonst überdeckt es den XP-Moment.
    @State private var countDone = false
    @State private var badgesClosed = false

    private var showsBadges: Bool { countDone && !badgesClosed && !summary.newBadges.isEmpty }

    var body: some View {
        let costBefore = XP.cost(ofLevel: summary.levelBefore)
        let leveledUp = summary.levelAfter.level > summary.levelBefore && shown >= costBefore - summary.xpIntoBefore
        let level = leveledUp ? summary.levelAfter.level : summary.levelBefore
        let into = leveledUp ? summary.levelAfter.into : min(summary.xpIntoBefore + shown, costBefore)
        let needed = leveledUp ? summary.levelAfter.needed : costBefore

        ZStack {
            GlowBackground()
            ScrollView {
                VStack(spacing: 12) {
                    hero

                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("+\(Fmt.int(shown)) XP")
                                .font(AppFont.number(52))
                                .foregroundStyle(summary.comeback == nil ? Theme.xp : Theme.goldInk)
                                .monospacedDigit()
                                .contentTransition(.numericText())
                            Spacer()
                            if leveledUp {
                                Pill(text: "Level \(level)!", background: Theme.xpSoft)
                                    .transition(.scale.combined(with: .opacity))
                            }
                        }
                        if let comeback = summary.comeback {
                            muscleMemoryBadge(comeback.multiplier)
                        }
                        ForEach(summary.lines) { line in
                            HStack {
                                Text(line.title)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(Theme.muted)
                                Spacer()
                                Text("+\(line.xp)")
                                    .font(.system(size: 14, weight: .heavy))
                                    .foregroundStyle(Theme.fg)
                            }
                        }
                        if let comeback = summary.comeback {
                            Rectangle()
                                .fill(Theme.trackStrong)
                                .frame(height: 1)
                            HStack {
                                Text(L("Zwischensumme", "Subtotal"))
                                    .foregroundStyle(Theme.muted)
                                Spacer()
                                Text("\(comeback.subtotal)")
                                    .font(.system(size: 14, weight: .heavy))
                                    .foregroundStyle(Theme.fg)
                            }
                            .font(.system(size: 14, weight: .semibold))
                            HStack {
                                Text("Muscle Memory ×\(comeback.multiplier)")
                                Spacer()
                                Text("\(comeback.subtotal * comeback.multiplier)")
                            }
                            .font(.system(size: 15, weight: .heavy))
                            .foregroundStyle(Theme.goldInk)
                        }
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text("Level \(level) · \(Fmt.int(into)) / \(Fmt.int(needed)) XP")
                                Spacer()
                                Text(L("\(Fmt.int(needed - into)) bis Level \(level + 1)", "\(Fmt.int(needed - into)) to level \(level + 1)"))
                            }
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Theme.muted)
                            ProgressBar(value: Double(into) / Double(max(needed, 1)), color: Theme.xp, height: 12)
                        }
                        .padding(.top, 4)
                    }
                    .glassCard(padding: 14)
                    .animation(.spring(response: 0.4, dampingFraction: 0.7), value: leveledUp)

                    if let comeback = summary.comeback {
                        comebackCard(comeback)
                    }

                    ForEach(summary.records, id: \.self) { record in
                        HStack(spacing: 12) {
                            Image(systemName: "trophy.fill")
                                .font(.system(size: 18))
                                .foregroundStyle(Color(red: 0.16, green: 0.10, blue: 0))
                                .frame(width: 40, height: 40)
                                .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Theme.gold))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(L("Neuer Rekord", "New record"))
                                    .font(.system(size: 15, weight: .heavy))
                                    .foregroundStyle(Theme.fg)
                                Text(record)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(Theme.goldInk)
                            }
                            Spacer()
                        }
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.goldSoft))
                    }

                    // Train Together: Nur sichtbar, wenn jemand dabei war.
                    TogetherSummaryCard()

                    HStack(spacing: 14) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(summary.streak == 1 ? L("1 Woche Streak", "1-week streak") : L("\(summary.streak) Wochen Streak", "\(summary.streak)-week streak"))
                                .font(AppFont.number(30))
                                .foregroundStyle(Theme.fg)
                            Text(summary.goalReachedNow ? L("Diese Woche ist gesichert.", "This week is locked in.") : L("Weiter so, jedes Training zählt.", "Keep going, every workout counts."))
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Theme.muted)
                        }
                        Spacer()
                        Image(systemName: "flame.fill")
                            .font(.system(size: 30))
                            .foregroundStyle(LinearGradient(colors: [Theme.gold, Theme.ember], startPoint: .top, endPoint: .bottom))
                    }
                    .glassCard(padding: 14)
                }
                .padding(.horizontal, 16)
                .padding(.top, 24)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
        }
        .safeAreaInset(edge: .bottom) {
            Button(L("Weiter", "Continue")) { onClose() }
                .buttonStyle(ChunkyButtonStyle())
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
        }
        .overlay {
            if showsBadges {
                BadgeUnlockView(badges: summary.newBadges) {
                    withAnimation(Motion.easeOut(0.2)) { badgesClosed = true }
                }
                .transition(.opacity)
            }
        }
        .task {
            await countUp()
        }
    }

    private var hero: some View {
        VStack(spacing: 8) {
            Image(systemName: "flame.fill")
                .font(.system(size: 46))
                .foregroundStyle(LinearGradient(colors: [Theme.gold, Theme.ember], startPoint: .top, endPoint: .bottom))
                .frame(width: 92, height: 92)
                .background(Circle().fill(Theme.emberSoft))
                .padding(10)
                .background(Circle().fill(Theme.emberSoft.opacity(0.5)))
            Text(summary.goalReachedNow ? L("Wochenziel geschafft!", "Weekly goal done!") : L("Training geschafft!", "Workout done!"))
                .font(AppFont.title(30))
                .foregroundStyle(Theme.fg)
                .multilineTextAlignment(.center)
            Text("\(summary.title) · \(Int(summary.duration / 60)) min · \(Fmt.int(Int(summary.volume))) kg · " + L("\(summary.setCount) Sätze", "\(summary.setCount) sets"))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 4)
    }

    // MARK: Comeback (Variante D)

    private func muscleMemoryBadge(_ multiplier: Int) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "flame.fill")
                .font(.system(size: 13, weight: .bold))
            Text("Muscle Memory · \(multiplier)×")
                .font(.system(size: 14, weight: .heavy))
        }
        .foregroundStyle(Theme.onAccent)
        .padding(.horizontal, 14)
        .frame(height: 32)
        .background(Capsule().fill(Theme.ember))
        .background(Capsule().fill(Theme.emberDeep).offset(y: 4))
        .padding(.bottom, 4)
        .accessibilityElement(children: .combine)
    }

    private func comebackCard(_ comeback: SummaryComeback) -> some View {
        let title: String
        let detail: String
        if comeback.reachedBest {
            title = L("Bestmarke zurück: Level \(comeback.levelAfter)", "Best level back: level \(comeback.levelAfter)")
            detail = L("Du bist wieder auf deinem alten Stand. Ab jetzt gibt es normale XP.", "You're back where you were. Normal XP from now on.")
        } else {
            let gap = comeback.bestLevel - comeback.levelAfter
            title = comeback.levelAfter > comeback.levelBefore
                ? L("Level \(comeback.levelAfter) zurückerobert", "Level \(comeback.levelAfter) reclaimed")
                : L("Comeback läuft", "Comeback in progress")
            detail = gap == 1
                ? L("Nur noch ein Level bis zu deiner Bestmarke", "Just one level to your best")
                : L("Noch \(gap) Level bis zu deiner Bestmarke", "\(gap) levels to your best")
        }

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Text("\(comeback.levelAfter)")
                    .font(AppFont.number(32))
                    .foregroundStyle(Theme.onData)
                    .frame(width: 56, height: 56)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.xp))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 17, weight: .heavy))
                        .foregroundStyle(Theme.fg)
                    Text(detail)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.track)
                    Capsule()
                        .fill(LinearGradient(colors: [Theme.xp, Theme.ember], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(12, geo.size.width * min(max(comeback.progress, 0), 1)))
                }
            }
            .frame(height: 12)
            .accessibilityElement()
            .accessibilityLabel(L("Weg zu Level \(comeback.bestLevel)", "Way to level \(comeback.bestLevel)"))
            .accessibilityValue(Fmt.percent(comeback.progress))

            HStack {
                if let left = comeback.trainingsLeft, !comeback.reachedBest {
                    Text(left == 1 ? L("etwa 1 Training", "about 1 workout") : L("etwa \(left) Trainings", "about \(left) workouts"))
                        .foregroundStyle(Theme.muted)
                }
                Spacer()
                Text("Level \(comeback.bestLevel)")
                    .foregroundStyle(Theme.goldInk)
            }
            .font(.system(size: 12, weight: .bold))

            if !comeback.reachedBest {
                Text(L("Doppelte XP gilt, bis du wieder Level \(comeback.bestLevel) erreichst.", "Double XP lasts until you're back at level \(comeback.bestLevel)."))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(LinearGradient(colors: [Theme.xp.opacity(0.30), Theme.ember.opacity(0.22)], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Theme.trackStrong, lineWidth: 1))
    }

    private func countUp() async {
        let target = summary.xpGained
        if reduceMotion || target == 0 {
            shown = target
            countDone = true
            return
        }
        let steps = 40
        for step in 1...steps {
            try? await Task.sleep(nanoseconds: 30_000_000)
            if Task.isCancelled { return }
            let progress = Double(step) / Double(steps)
            let eased = 1 - pow(1 - progress, 3)
            withAnimation(.linear(duration: 0.03)) {
                shown = Int((Double(target) * eased).rounded())
            }
        }
        Haptics.success()
        // Kurz durchatmen, damit die XP-Zahl ankommt, bevor ein Abzeichen darüber erscheint.
        try? await Task.sleep(for: .milliseconds(350))
        if Task.isCancelled { return }
        countDone = true
    }
}
