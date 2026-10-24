import SwiftUI

/// Abschluss-Bildschirm: XP zählen hoch, Level, Rekorde, Streak.
struct WorkoutSummaryView: View {
    let summary: WorkoutSummary
    var onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = 0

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
                                .foregroundStyle(Theme.violet)
                                .monospacedDigit()
                                .contentTransition(.numericText())
                            Spacer()
                            if leveledUp {
                                Pill(text: "Level \(level)!", background: Theme.violetSoft)
                                    .transition(.scale.combined(with: .opacity))
                            }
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
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text("Level \(level) · \(Fmt.int(into)) / \(Fmt.int(needed)) XP")
                                Spacer()
                                Text(L("\(Fmt.int(needed - into)) bis Level \(level + 1)", "\(Fmt.int(needed - into)) to level \(level + 1)"))
                            }
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Theme.muted)
                            ProgressBar(value: Double(into) / Double(max(needed, 1)), color: Theme.violet, height: 12)
                        }
                        .padding(.top, 4)
                    }
                    .glassCard(padding: 14)
                    .animation(.spring(response: 0.4, dampingFraction: 0.7), value: leveledUp)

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

    private func countUp() async {
        let target = summary.xpGained
        if reduceMotion || target == 0 {
            shown = target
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
    }
}
