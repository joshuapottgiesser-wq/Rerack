//
//  AchievementsView.swift
//
//  Tab „Erfolge“: aktuelles Level mit Fortschritt und die Abzeichen.
//  Alle Werte kommen aus der zwischengespeicherten `ProgressEngine`.
//  Abzeichen seit 29.10.2026 nach „Runde 2“ (`BadgeCatalog`, `BadgeTile`): Familien mit Stufen. Neu verdiente
//  Abzeichen werden beim nächsten Öffnen einmal geschmiedet (Joshi: „beim ersten Sehen“).
//

import SwiftUI
import SwiftData

/// Erfolge: Level und Abzeichen.
struct AchievementsView: View {
    @Query(filter: #Predicate<Workout> { $0.finishedAt != nil }, sort: \Workout.startedAt)
    private var workouts: [Workout]
    @AppStorage("weeklyGoal") private var weeklyGoal = 3
    @State private var showLevel = false
    /// Verdient, aber noch nicht geschmiedet gezeigt. Wird beim Öffnen gefüllt und nacheinander geleert.
    @State private var pending: Set<String> = []
    @State private var forgeTask: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let engine = ProgressCache.shared.engine(workouts: workouts, weeklyGoal: weeklyGoal)
        let level = engine.level
        let families = BadgeCatalog.families(engine: engine)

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

                        ForEach(families) { family in
                            familySection(family)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
                .tabContentEntrance()
                .onAppear { forgeNewBadges(families) }
                .onDisappear { forgeTask?.cancel() }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showLevel) {
                LevelDetailSheet(engine: engine)
            }
        }
    }

    // MARK: Abzeichen

    private func familySection(_ family: BadgeFamily) -> some View {
        let unlocked = family.badges.filter(\.unlocked).count
        return VStack(alignment: .leading, spacing: 8) {
            SectionTitle(title: family.title, detail: L("\(unlocked) von \(family.badges.count)", "\(unlocked) of \(family.badges.count)"))
            Text(family.subtitle)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: 3), spacing: 16) {
                ForEach(family.badges) { badge in
                    BadgeTile(badge: badge, showUnlocked: badge.unlocked && !pending.contains(badge.id))
                }
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 6)
            .glassCard(radius: 22, padding: 8)
        }
        .padding(.top, 10)
    }

    /// Neu verdiente Abzeichen: erst grau zeigen, dann nacheinander schmieden (Werte aus `Motion`).
    /// Gleich als gesehen merken, damit es beim Wechseln des Tabs nicht von vorn beginnt.
    private func forgeNewBadges(_ families: [BadgeFamily]) {
        let order = families.flatMap(\.badges).filter(\.unlocked).map(\.id)
        let seen = BadgeSeen.ids
        let fresh = order.filter { !seen.contains($0) }
        guard !fresh.isEmpty else { return }
        BadgeSeen.markSeen(fresh)
        // Mit „Bewegung reduzieren“ nur sanfter Farbwechsel, ohne Federn, Ring und Vibrations-Folge.
        let animation = reduceMotion ? Motion.easeOut(0.2) : Motion.alive
        pending = Set(fresh)
        forgeTask?.cancel()
        forgeTask = Task { @MainActor in
            // Kurz die grauen Rohlinge zeigen, sonst sieht man das Schmieden nicht.
            try? await Task.sleep(for: .milliseconds(500))
            for (index, id) in fresh.enumerated() {
                if Task.isCancelled { break }
                if index < 8 && !reduceMotion { Haptics.tap() }
                _ = withAnimation(animation) { pending.remove(id) }
                try? await Task.sleep(for: .seconds(Motion.stagger))
            }
            // Abgebrochen (Tab gewechselt): Rest ohne Animation fertig zeigen, nichts bleibt grau hängen.
            pending = []
        }
    }
}
