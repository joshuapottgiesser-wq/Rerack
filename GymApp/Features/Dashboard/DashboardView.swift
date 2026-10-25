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
                    // Eine Frage zuerst: Bin ich diese Woche im Plan? Danach Quests, Level und Volumen.
                    // Volumen steht bewusst zuletzt und ohne Ziel, weil Erscheinen mehr zählt als Masse.
                    VStack(alignment: .leading, spacing: 12) {
                        header

                        if let comeback {
                            ComebackDashboard(status: comeback, engine: engine)
                        } else {
                            Text(headline(remaining: remaining))
                                .font(AppFont.title(28))
                                .foregroundStyle(Theme.fg)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.bottom, 2)

                            weekCard(engine: engine, done: doneThisWeek)
                        }

                        questCard(quests: quests)

                        // Im Comeback zeigt der Ring das Level schon, die Zeile wäre doppelt.
                        if comeback == nil {
                            levelRow(level: level)
                        }

                        volumeCard(engine: engine)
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

    private var header: some View {
        HStack(spacing: 8) {
            Text(Fmt.longDay(.now))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.muted)
            Spacer()
            SettingsButton()
        }
    }

    /// Hauptelement: Trainings dieser Woche, Wochentage und Streak in einer Karte.
    private func weekCard(engine: ProgressEngine, done: Int) -> some View {
        let trained = engine.trainedWeekdaysThisWeek
        let today = engine.todayIndex
        let streak = engine.streakWeeks
        let letters = AppLanguage.isEnglish ? ["M", "T", "W", "T", "F", "S", "S"] : ["M", "D", "M", "D", "F", "S", "S"]
        let streakText: String = {
            switch streak {
            case 0: return L("Schaff dein Wochenziel, dann startet deine Streak", "Hit your weekly goal to start a streak")
            case 1: return L("1 Woche Streak", "1-week streak")
            default: return L("\(streak) Wochen Streak", "\(streak)-week streak")
            }
        }()

        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(done)")
                        .font(AppFont.number(56))
                        .foregroundStyle(Theme.fg)
                    Text("/ \(weeklyGoal)")
                        .font(AppFont.number(30))
                        .foregroundStyle(Theme.muted)
                    Text(L("Trainings diese Woche", "workouts this week"))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .padding(.leading, 4)
                    Spacer(minLength: 0)
                }
                .monospacedDigit()
                ProgressBar(value: Double(done) / Double(max(weeklyGoal, 1)), color: Theme.ember, height: 12)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L("\(done) von \(weeklyGoal) Trainings diese Woche", "\(done) of \(weeklyGoal) workouts this week"))

            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { day in
                    VStack(spacing: 4) {
                        dayDot(trained: trained.contains(day), isToday: day == today)
                        Text(letters[day])
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(day == today ? Theme.fg : Theme.muted)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L("Trainiert an \(trained.count) Tagen diese Woche", "Trained on \(trained.count) days this week"))

            HStack(spacing: 8) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(LinearGradient(colors: [Theme.gold, Theme.ember], startPoint: .top, endPoint: .bottom))
                    .accessibilityHidden(true)
                Text(streakText)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(streak > 0 ? Theme.fg : Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    @ViewBuilder
    private func dayDot(trained: Bool, isToday: Bool) -> some View {
        if trained {
            Circle().fill(Theme.ember).frame(width: 16, height: 16)
        } else if isToday {
            Circle().strokeBorder(Theme.ember, style: StrokeStyle(lineWidth: 2, dash: [3, 2])).frame(width: 16, height: 16)
        } else {
            Circle().fill(Theme.track).frame(width: 16, height: 16)
        }
    }

    /// Schmale Zeile statt eigener Karte: Level, Fortschritt, XP bis zum nächsten Level.
    private func levelRow(level: (level: Int, into: Int, needed: Int)) -> some View {
        HStack(spacing: 14) {
            Text("Level \(level.level)")
                .font(AppFont.number(24))
                .foregroundStyle(Theme.fg)
                .fixedSize()
            VStack(alignment: .leading, spacing: 6) {
                ProgressBar(value: Double(level.into) / Double(max(level.needed, 1)), color: Theme.violet)
                Text(L("\(Fmt.int(level.needed - level.into)) XP bis Level \(level.level + 1)", "\(Fmt.int(level.needed - level.into)) XP to level \(level.level + 1)"))
                    .font(AppFont.label)
                    .foregroundStyle(Theme.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: 14)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("Level \(level.level), noch \(Fmt.int(level.needed - level.into)) XP bis Level \(level.level + 1)", "Level \(level.level), \(Fmt.int(level.needed - level.into)) XP to level \(level.level + 1)"))
    }

    /// Volumen der letzten 8 Wochen als neutrale Kurve: kein Ziel, keine Bewertung.
    private func volumeCard(engine: ProgressEngine) -> some View {
        let weeks = engine.weeklyVolumes(weeks: 8)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(L("Volumen", "Volume"))
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(Theme.fg)
                Spacer()
                Text(Fmt.tons(engine.volumeThisWeek))
                    .font(AppFont.number(24))
                    .foregroundStyle(Theme.fg)
                Text(L("diese Woche", "this week"))
                    .font(AppFont.label)
                    .foregroundStyle(Theme.muted)
            }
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
            Text(L("Tonnen pro Woche, letzte 8 Wochen. Details im Tab Statistik.", "Tonnes per week, last 8 weeks. Details in the Stats tab."))
                .font(AppFont.label)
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
