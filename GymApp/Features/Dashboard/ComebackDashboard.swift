//
//  ComebackDashboard.swift
//
//  Ersetzt nach einer längeren Pause die Wochen-Kacheln auf dem Dashboard (Comeback-Variante C).
//  Zeigt das aktuelle Level, die alte Bestmarke als goldenen Schatten und den Rückweg der nächsten 14 Tage.
//  Die Zahlen kommen aus `ProgressEngine.comeback`.
//

import SwiftUI

/// Dashboard nach einer längeren Pause (Comeback-Variante C, „Schatten“):
/// Ring mit aktuellem Level, Bestmarke als goldener gestrichelter Schatten, 14-Tage-Leiste.
struct ComebackDashboard: View {
    let status: ComebackStatus
    let engine: ProgressEngine

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Pill(text: L("Muscle Memory · \(XP.muscleMemoryFactor)× XP", "Muscle memory · \(XP.muscleMemoryFactor)× XP"), background: Theme.goldSoft)
                Pill(text: status.trainingsLeft == 1 ? L("noch ~1 Training", "~1 workout left") : L("noch ~\(status.trainingsLeft) Trainings", "~\(status.trainingsLeft) workouts left"))
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(L("Willkommen zurück", "Welcome back"))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                Text(L("Comeback läuft.", "Comeback in progress."))
                    .font(AppFont.title(28))
                    .foregroundStyle(Theme.fg)
            }

            ringCard
            pathCard
        }
    }

    // MARK: Ring mit Schatten

    private var ringCard: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .stroke(Theme.track, lineWidth: 16)
                Circle()
                    .stroke(Theme.gold.opacity(0.42), style: StrokeStyle(lineWidth: 16, dash: [4, 8]))
                Circle()
                    .trim(from: 0, to: max(status.progress, 0.001))
                    .stroke(Theme.ember, style: StrokeStyle(lineWidth: 16, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Circle()
                    .fill(Theme.gold)
                    .frame(width: 12, height: 12)
                    .offset(y: -80)
                VStack(spacing: 2) {
                    Text("\(status.level)")
                        .font(AppFont.number(72))
                        .foregroundStyle(Theme.fg)
                    Text(L("Schatten: Level \(status.bestLevel)", "Shadow: level \(status.bestLevel)"))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Theme.goldInk)
                }
            }
            .frame(width: 160, height: 160)
            .padding(8)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.8), value: status.progress)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L("Level \(status.level), Bestmarke Level \(status.bestLevel)", "Level \(status.level), best level \(status.bestLevel)"))
            .accessibilityValue(L("\(Fmt.percent(status.progress)) des Rückwegs geschafft", "\(Fmt.percent(status.progress)) of the way back"))

            Text(message)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .glassCard(radius: 28, padding: 18)
    }

    /// Der feste Text aus dem Design gilt, solange die Schätzung bei etwa zwei Wochen liegt.
    /// Bei größerem Abstand wird ehrlich die geschätzte Wochenzahl genannt.
    private var message: String {
        let weeks = Int((Double(status.trainingsLeft) / Double(max(engine.weeklyGoal, 1))).rounded(.up))
        if weeks <= 2 {
            return L("Keine Sorge, dein Muscle Memory hat nichts vergessen. In zwei Wochen kannst du wieder auf deinem alten Stand sein.",
                     "Don't worry, your muscle memory hasn't forgotten anything. In two weeks you can be back where you were.")
        }
        return L("Keine Sorge, dein Muscle Memory hat nichts vergessen. In etwa \(weeks) Wochen kannst du wieder auf deinem alten Stand sein.",
                 "Don't worry, your muscle memory hasn't forgotten anything. In about \(weeks) weeks you can be back where you were.")
    }

    // MARK: 14-Tage-Leiste

    private var pathCard: some View {
        let calendar = engine.calendar
        let today = calendar.startOfDay(for: engine.now)
        let start = status.startedAt.map { calendar.startOfDay(for: $0) } ?? today
        let days = (0..<14).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
        let trainedDays = Set(engine.workouts.map { calendar.startOfDay(for: $0.startedAt) })
        let total = status.trainingsDone + status.trainingsLeft

        return VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: L("Dein Rückweg", "Your way back"),
                         detail: L("\(status.trainingsDone) von ~\(total) Trainings", "\(status.trainingsDone) of ~\(total) workouts"))

            HStack(spacing: 4) {
                ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                    dayCell(trained: trainedDays.contains(day), isToday: day == today, isGoal: index == days.count - 1)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L("14 Tage, \(status.trainingsDone) Trainings erledigt", "14 days, \(status.trainingsDone) workouts done"))

            HStack {
                Text(start == today ? L("Heute", "Today") : Fmt.shortDay(start))
                    .foregroundStyle(Theme.muted)
                Spacer()
                Text(L("Ziel: wieder Level \(status.bestLevel)", "Goal: back to level \(status.bestLevel)"))
                    .foregroundStyle(Theme.goldInk)
            }
            .font(.system(size: 11, weight: .bold))
        }
        .glassCard(radius: 22, padding: 14)
    }

    @ViewBuilder
    private func dayCell(trained: Bool, isToday: Bool, isGoal: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        Group {
            if trained {
                shape.fill(Theme.ember)
            } else if isToday {
                shape.strokeBorder(Theme.gold.opacity(0.7), style: StrokeStyle(lineWidth: 2, dash: [3, 2]))
            } else if isGoal {
                shape.fill(Theme.gold.opacity(0.9))
            } else {
                shape.fill(Theme.track)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 22)
    }
}
