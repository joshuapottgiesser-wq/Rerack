import SwiftUI
import SwiftData

/// Erfolge: Level, Abzeichen und Einstellungen.
struct AchievementsView: View {
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<Workout> { $0.finishedAt != nil }, sort: \Workout.startedAt)
    private var workouts: [Workout]
    @AppStorage("weeklyGoal") private var weeklyGoal = 3
    @AppStorage("restSeconds") private var restSeconds = 90

    @State private var confirmDeleteDemo = false

    var body: some View {
        let engine = ProgressEngine(workouts: workouts, weeklyGoal: weeklyGoal)
        let level = engine.level
        let hasDemo = workouts.contains { $0.isDemo }

        NavigationStack {
            ZStack {
                GlowBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Erfolge")
                            .font(AppFont.title(32))
                            .foregroundStyle(Theme.fg)

                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .firstTextBaseline) {
                                Text("Level \(level.level)")
                                    .font(AppFont.number(44))
                                    .foregroundStyle(Theme.violet)
                                Spacer()
                                Text("\(Fmt.int(engine.totalXP)) XP gesamt")
                                    .font(AppFont.label)
                                    .foregroundStyle(Theme.muted)
                            }
                            ProgressBar(value: Double(level.into) / Double(level.needed), color: Theme.violet, height: 12)
                            Text("\(Fmt.int(level.needed - level.into)) XP bis Level \(level.level + 1)")
                                .font(AppFont.label)
                                .foregroundStyle(Theme.muted)
                        }
                        .glassCard(padding: 16)

                        SectionTitle(title: "Abzeichen")
                            .padding(.top, 4)
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                            ForEach(badges(engine: engine)) { badge in
                                badgeView(badge)
                            }
                        }

                        SectionTitle(title: "Einstellungen")
                            .padding(.top, 8)
                        VStack(spacing: 0) {
                            Stepper(value: $weeklyGoal, in: 1...7) {
                                settingLabel("Wochenziel", value: weeklyGoal == 1 ? "1 Training" : "\(weeklyGoal) Trainings")
                            }
                            .padding(.vertical, 8)
                            Divider()
                            Stepper(value: $restSeconds, in: 30...300, step: 15) {
                                settingLabel("Pausenzeit", value: Fmt.duration(Double(restSeconds)) + " min")
                            }
                            .padding(.vertical, 8)
                            if hasDemo {
                                Divider()
                                Button(role: .destructive) {
                                    confirmDeleteDemo = true
                                } label: {
                                    Label("Beispieldaten löschen", systemImage: "trash")
                                        .font(.system(size: 15, weight: .bold))
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .padding(.vertical, 12)
                            }
                        }
                        .glassCard(padding: 14)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
            }
            .toolbar(.hidden, for: .navigationBar)
            .confirmationDialog("Beispieldaten löschen?", isPresented: $confirmDeleteDemo, titleVisibility: .visible) {
                Button("Löschen", role: .destructive) { deleteDemo() }
                Button("Abbrechen", role: .cancel) {}
            } message: {
                Text("Die mitgelieferten Beispiel-Trainings werden entfernt. Deine eigenen Trainings bleiben erhalten.")
            }
        }
    }

    private func settingLabel(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Theme.fg)
            Text(value)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.muted)
        }
    }

    // MARK: Abzeichen

    struct Badge: Identifiable {
        let id: String
        let title: String
        let detail: String
        let symbol: String
        let unlocked: Bool
    }

    private func badges(engine: ProgressEngine) -> [Badge] {
        let count = engine.workouts.count
        let records = engine.recordDates.count
        let tons = engine.totalVolume / 1000
        return [
            Badge(id: "first", title: "Erster Schritt", detail: "1 Training", symbol: "figure.strengthtraining.traditional", unlocked: count >= 1),
            Badge(id: "ten", title: "Dranbleiber", detail: "10 Trainings", symbol: "10.circle.fill", unlocked: count >= 10),
            Badge(id: "fifty", title: "Eiserner Wille", detail: "50 Trainings", symbol: "50.circle.fill", unlocked: count >= 50),
            Badge(id: "streak4", title: "Feuer", detail: "4 Wochen Streak", symbol: "flame.fill", unlocked: engine.streakWeeks >= 4),
            Badge(id: "record", title: "Rekordjäger", detail: "Erster Rekord", symbol: "trophy.fill", unlocked: records >= 1),
            Badge(id: "hundred", title: "100 Tonnen", detail: "Gesamtvolumen", symbol: "scalemass.fill", unlocked: tons >= 100)
        ]
    }

    private func badgeView(_ badge: Badge) -> some View {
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
        .accessibilityValue(badge.unlocked ? "freigeschaltet" : "noch gesperrt")
    }

    private func deleteDemo() {
        let descriptor = FetchDescriptor<Workout>(predicate: #Predicate<Workout> { $0.isDemo })
        if let demo = try? context.fetch(descriptor) {
            demo.forEach { context.delete($0) }
        }
        try? context.save()
    }
}
