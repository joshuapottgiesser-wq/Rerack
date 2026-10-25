import SwiftUI
import SwiftData
import Charts

struct DashboardView: View {
    @Environment(WorkoutCoordinator.self) private var coordinator
    @Query(filter: #Predicate<Workout> { $0.finishedAt != nil }, sort: \Workout.startedAt)
    private var workouts: [Workout]
    @Query(filter: #Predicate<Workout> { $0.finishedAt == nil }, sort: \Workout.startedAt, order: .reverse)
    private var running: [Workout]
    @AppStorage("weeklyGoal") private var weeklyGoal = 3

    var body: some View {
        let engine = ProgressEngine(workouts: workouts, weeklyGoal: weeklyGoal)
        let level = engine.level
        let doneThisWeek = engine.fullTrainingsThisWeek
        let remaining = max(0, weeklyGoal - doneThisWeek)
        let quests = engine.quests
        let comeback = engine.comeback

        NavigationStack {
            ZStack {
                GlowBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        header(streak: engine.streakWeeks, level: level.level)

                        if let comeback {
                            ComebackDashboard(status: comeback, engine: engine)
                        } else {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(Fmt.longDay(.now))
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(Theme.muted)
                                Text(headline(remaining: remaining))
                                    .font(AppFont.title(28))
                                    .foregroundStyle(Theme.fg)
                                    .fixedSize(horizontal: false, vertical: true)
                            }

                            ringsCard(
                                trainings: Double(doneThisWeek) / Double(max(weeklyGoal, 1)),
                                trainingsLabel: "\(doneThisWeek)/\(weeklyGoal)",
                                volume: engine.volumeThisWeek / max(engine.volumeTarget, 1),
                                quests: quests
                            )
                        }

                        HStack(alignment: .top, spacing: 12) {
                            streakCard(engine: engine)
                            xpCard(level: level)
                        }

                        volumeCard(engine: engine)

                        questCard(quests: quests)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 12)
                }
                .scrollIndicators(.hidden)
                // Hauptaktion immer erreichbar, fest über der Tab-Leiste. Der Inhalt scrollt dahinter
                // und bekommt automatisch genug Abstand, damit nichts verdeckt wird.
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    primaryButton(running: running.first, comeback: comeback != nil)
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 8)
                        .background(alignment: .bottom) {
                            LinearGradient(colors: [Theme.bg.opacity(0), Theme.bg.opacity(0.92)], startPoint: .top, endPoint: .center)
                                .ignoresSafeArea(edges: .bottom)
                                .allowsHitTesting(false)
                        }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private func headline(remaining: Int) -> String {
        switch remaining {
        case 0: return L("Wochenziel geschafft. Stark!", "Weekly goal done. Strong!")
        case 1: return L("Noch 1 Training bis zu deinem Wochenziel", "1 more workout to reach your weekly goal")
        default: return L("Noch \(remaining) Trainings bis zu deinem Wochenziel", "\(remaining) more workouts to reach your weekly goal")
        }
    }

    // MARK: Teile

    /// Die eine Hauptaktion des Dashboards. Läuft ein Training, wird daraus „Fortsetzen“,
    /// damit es nie zwei konkurrierende Hauptbuttons gibt.
    @ViewBuilder
    private func primaryButton(running workout: Workout?, comeback: Bool) -> some View {
        if let workout {
            Button {
                Haptics.medium()
                coordinator.activeWorkout = workout
            } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(L("Training fortsetzen", "Resume workout"))
                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            Text(Names.show(workout.title) + " · " + Fmt.duration(context.date.timeIntervalSince(workout.startedAt)) + " · " + L("\(workout.doneSetCount) Sätze", "\(workout.doneSetCount) sets"))
                                .font(.system(size: 13, weight: .bold))
                                .monospacedDigit()
                                .lineLimit(1)
                                .opacity(0.9)
                        }
                    }
                    Spacer(minLength: 8)
                    buttonIcon("play.fill")
                }
                .padding(.leading, 22)
                .padding(.trailing, 8)
            }
            .buttonStyle(ChunkyButtonStyle(height: 64))
            .accessibilityHint(L("Öffnet das laufende Training", "Opens the running workout"))
        } else {
            Button {
                Haptics.medium()
                coordinator.showStart = true
            } label: {
                HStack {
                    Text(comeback ? L("Training starten · \(XP.muscleMemoryFactor)× XP", "Start workout · \(XP.muscleMemoryFactor)× XP") : L("Training starten", "Start workout"))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 8)
                    buttonIcon("arrow.right")
                }
                .padding(.leading, 22)
                .padding(.trailing, 8)
            }
            .buttonStyle(ChunkyButtonStyle())
        }
    }

    private func buttonIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 18, weight: .heavy))
            .frame(width: 44, height: 44)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.22)))
            .accessibilityHidden(true)
    }

    private func header(streak: Int, level: Int) -> some View {
        HStack(spacing: 8) {
            Pill(text: streak == 1 ? L("1 Woche", "1 week") : L("\(streak) Wochen", "\(streak) weeks"), systemImage: "flame.fill", iconColor: Theme.ember, background: Theme.emberSoft)
            Pill(text: "Level \(level)", background: Theme.violetSoft)
            Spacer()
            SettingsButton()
        }
    }

    private func ringsCard(trainings: Double, trainingsLabel: String, volume: Double, quests: [Quest]) -> some View {
        let questsDone = quests.filter(\.done).count
        return HStack(spacing: 18) {
            GoalRings(rings: [
                RingSpec(value: trainings, color: Theme.ember),
                RingSpec(value: volume, color: Theme.violet),
                RingSpec(value: Double(questsDone) / Double(max(quests.count, 1)), color: Theme.teal)
            ])
            .frame(width: 124, height: 124)
            .accessibilityElement()
            .accessibilityLabel(L("Wochenringe", "Weekly rings"))
            .accessibilityValue(L("Trainings \(trainingsLabel), Volumen \(Fmt.percent(volume)), Quests \(questsDone) von \(quests.count)", "Workouts \(trainingsLabel), volume \(Fmt.percent(volume)), quests \(questsDone) of \(quests.count)"))

            VStack(spacing: 8) {
                ringLegend(color: Theme.ember, label: L("Trainings", "Workouts"), value: trainingsLabel)
                ringLegend(color: Theme.violet, label: L("Volumen", "Volume"), value: Fmt.percent(min(volume, 9.99)))
                ringLegend(color: Theme.teal, label: "Quests", value: "\(questsDone)/\(quests.count)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private func ringLegend(color: Color, label: String, value: String) -> some View {
        HStack(spacing: 8) {
            Circle().fill(color).frame(width: 10, height: 10)
            Text(label)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.muted)
            Spacer()
            Text(value)
                .font(AppFont.number(26))
                .foregroundStyle(Theme.fg)
                .monospacedDigit()
        }
    }

    private func streakCard(engine: ProgressEngine) -> some View {
        let trained = engine.trainedWeekdaysThisWeek
        let today = engine.todayIndex
        let letters = AppLanguage.isEnglish ? ["M", "T", "W", "T", "F", "S", "S"] : ["M", "D", "M", "D", "F", "S", "S"]
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(LinearGradient(colors: [Theme.gold, Theme.ember], startPoint: .top, endPoint: .bottom))
                VStack(alignment: .leading, spacing: 0) {
                    Text(L("\(engine.streakWeeks) Wo.", "\(engine.streakWeeks) wk"))
                        .font(AppFont.number(30))
                        .foregroundStyle(Theme.fg)
                    Text("Streak")
                        .font(AppFont.label)
                        .foregroundStyle(Theme.muted)
                }
            }
            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { day in
                    VStack(spacing: 3) {
                        dayDot(trained: trained.contains(day), isToday: day == today)
                        Text(letters[day])
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Theme.muted)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L("\(trained.count) Trainings diese Woche", "\(trained.count) workouts this week"))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: 14)
    }

    @ViewBuilder
    private func dayDot(trained: Bool, isToday: Bool) -> some View {
        if trained {
            Circle().fill(Theme.ember).frame(width: 14, height: 14)
        } else if isToday {
            Circle().strokeBorder(Theme.ember, style: StrokeStyle(lineWidth: 2, dash: [3, 2])).frame(width: 14, height: 14)
        } else {
            Circle().fill(Theme.track).frame(width: 14, height: 14)
        }
    }

    private func xpCard(level: (level: Int, into: Int, needed: Int)) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Level \(level.level)")
                .font(AppFont.label)
                .foregroundStyle(Theme.muted)
            Text("\(Fmt.int(level.into)) XP")
                .font(AppFont.number(30))
                .foregroundStyle(Theme.fg)
            ProgressBar(value: Double(level.into) / Double(level.needed), color: Theme.violet)
            Text(L("\(Fmt.int(level.needed - level.into)) XP bis Level \(level.level + 1)", "\(Fmt.int(level.needed - level.into)) XP to level \(level.level + 1)"))
                .font(AppFont.label)
                .foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: 14)
    }

    private func volumeCard(engine: ProgressEngine) -> some View {
        let weeks = engine.weeklyVolumes(weeks: 8)
        let current = engine.volumeThisWeek
        let trend = engine.volumeTrend
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(L("Volumen · 8 Wochen", "Volume · 8 weeks"))
                    .font(.system(size: 14, weight: .bold))
                Spacer()
                Text(Fmt.tons(current))
                    .font(AppFont.number(24))
                if let trend {
                    Text((trend >= 0 ? "+" : "") + Fmt.percent(trend))
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(trend >= 0 ? Theme.good : Theme.goldInk)
                }
            }
            .foregroundStyle(Theme.fg)

            Chart(weeks) { week in
                AreaMark(x: .value("Woche", week.weekStart), y: .value("Volumen", week.value / 1000))
                    .foregroundStyle(LinearGradient(colors: [Theme.teal.opacity(0.28), Theme.teal.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.catmullRom)
                LineMark(x: .value("Woche", week.weekStart), y: .value("Volumen", week.value / 1000))
                    .foregroundStyle(Theme.teal)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.catmullRom)
            }
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .frame(height: 64)
            .accessibilityLabel(L("Wochenvolumen der letzten 8 Wochen", "Weekly volume, last 8 weeks"))

            Text(L("Tonnen pro Woche · Vorwoche im Vergleich zur Woche davor", "Tonnes per week · last week vs. the week before"))
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.muted)
        }
        .glassCard(padding: 14)
    }

    private func questCard(quests: [Quest]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: L("Wochen-Quests", "Weekly quests"), detail: L("\(quests.filter(\.done).count) von \(quests.count)", "\(quests.filter(\.done).count) of \(quests.count)"))
            ForEach(quests) { quest in
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(quest.done ? Theme.teal : Color.clear)
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(quest.done ? Color.clear : Theme.trackStrong, lineWidth: 2)
                        if quest.done {
                            Image(systemName: "checkmark")
                                .font(.system(size: 12, weight: .heavy))
                                .foregroundStyle(.white)
                        }
                    }
                    .frame(width: 24, height: 24)
                    Text(quest.title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(quest.done ? Theme.muted : Theme.fg)
                        .strikethrough(quest.done)
                    Spacer()
                    Text("+\(quest.xp) XP")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundStyle(Theme.violet)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .glassCard(padding: 14)
    }
}
