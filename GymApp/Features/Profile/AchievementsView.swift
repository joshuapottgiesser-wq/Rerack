//
//  AchievementsView.swift
//
//  Tab „Erfolge“: aktuelles Level mit Fortschritt und die Abzeichen.
//  Alle Werte kommen aus der zwischengespeicherten `ProgressEngine`.
//

import SwiftUI
import SwiftData

/// Erfolge: Level und Abzeichen.
struct AchievementsView: View {
    @Query(filter: #Predicate<Workout> { $0.finishedAt != nil }, sort: \Workout.startedAt)
    private var workouts: [Workout]
    @AppStorage("weeklyGoal") private var weeklyGoal = 3
    @State private var showLevel = false

    var body: some View {
        let engine = ProgressCache.shared.engine(workouts: workouts, weeklyGoal: weeklyGoal)
        let level = engine.level

        NavigationStack {
            ZStack {
                GlowBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text(L("Erfolge", "Awards"))
                                .font(AppFont.title(32))
                                .foregroundStyle(Theme.fg)
                            Spacer()
                            SettingsButton()
                        }

                        // Antippen öffnet die Level-Details (Joshi, 27.10.2026).
                        Button {
                            Haptics.tap()
                            showLevel = true
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text("Level \(level.level)")
                                        .font(AppFont.number(44))
                                        .foregroundStyle(Theme.violet)
                                    Spacer()
                                    Text(L("\(Fmt.int(engine.totalXP)) XP gesamt", "\(Fmt.int(engine.totalXP)) XP total"))
                                        .font(AppFont.label)
                                        .foregroundStyle(Theme.muted)
                                }
                                ProgressBar(value: Double(level.into) / Double(level.needed), color: Theme.violet, height: 12)
                                Text(L("\(Fmt.int(level.needed - level.into)) XP bis Level \(level.level + 1)",
                                       "\(Fmt.int(level.needed - level.into)) XP to level \(level.level + 1)"))
                                    .font(AppFont.label)
                                    .foregroundStyle(Theme.muted)
                            }
                            .overlay(alignment: .bottomTrailing) {
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(Theme.muted)
                                    .accessibilityHidden(true)
                            }
                            .glassCard(padding: 16)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint(L("Details zum Level öffnen", "Open level details"))

                        // Leerer Zustand: erklären, wie Level und Abzeichen funktionieren.
                        if workouts.isEmpty {
                            Text(L("Jedes Training bringt XP, damit steigst du im Level auf. Abzeichen zeigen, was du schon geschafft hast. Die grauen sind deine nächsten Ziele.",
                                   "Every workout earns XP, which levels you up. Badges show what you have achieved. The grey ones are your next goals."))
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(Theme.muted)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, 4)
                        }

                        SectionTitle(title: L("Abzeichen", "Badges"))
                            .padding(.top, 4)
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                            ForEach(BadgeCatalog.badges(engine: engine)) { badge in
                                badgeView(badge)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
                .tabContentEntrance()
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showLevel) {
                LevelDetailSheet(engine: engine)
            }
        }
    }

    // MARK: Abzeichen

    // Die Liste und ihre Regeln stehen in `BadgeCatalog` (29.10.2026).

    private func badgeView(_ badge: AwardBadge) -> some View {
        VStack(spacing: 6) {
            Image(systemName: badge.symbol)
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(badge.unlocked ? Theme.ember : Theme.muted.opacity(0.5))
                .frame(width: 52, height: 52)
                .background(Circle().fill(badge.unlocked ? Theme.emberSoft : Theme.track))
            Text(badge.title)
                .font(.system(size: 13, weight: .heavy))
                .foregroundStyle(badge.unlocked ? Theme.fg : Theme.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(badge.detail)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .glassCard(radius: 20, padding: 12)
        .accessibilityElement(children: .combine)
        .accessibilityValue(badge.unlocked ? L("freigeschaltet", "unlocked") : L("noch gesperrt", "locked"))
    }
}
