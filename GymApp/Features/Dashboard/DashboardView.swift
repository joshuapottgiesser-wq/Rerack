//
//  DashboardView.swift
//
//  Tab „Heute“. Raster B1: Woche als großes Quadrat, daneben zwei wählbare kleine Kacheln, darunter
//  wählbare Karten (`DashboardCustomizeView`), unten fest der Hauptbutton „Training starten“ bzw. „fortsetzen“.
//  Ohne eigene Auswahl: Streak und Rekorde, Kraftkurve und Wochen-Quests.
//  Alle Zahlen kommen aus der zwischengespeicherten `ProgressEngine` (`ProgressCache`).
//

import SwiftUI
import SwiftData
import Charts

struct DashboardView: View {
    @Environment(WorkoutCoordinator.self) private var coordinator
    @Environment(\.modelContext) private var context
    @Query(sort: \WorkoutTemplate.sortIndex) private var templates: [WorkoutTemplate]
    @AppStorage(WeeklyPlan.key) private var planRaw = ""
    @Query(filter: #Predicate<Workout> { $0.finishedAt != nil }, sort: \Workout.startedAt)
    private var workouts: [Workout]
    @Query(filter: #Predicate<Workout> { $0.finishedAt == nil }, sort: \Workout.startedAt, order: .reverse)
    private var running: [Workout]
    @AppStorage("weeklyGoal") private var weeklyGoal = 3
    @Environment(\.scenePhase) private var scenePhase
    @State private var showCardioLog = false
    @AppStorage(UserProfile.nameKey) private var userName = ""
    @AppStorage(DashboardLayout.smallTilesKey) private var smallTilesRaw = DashboardLayout.defaultSmallTiles
    @AppStorage(DashboardLayout.cardsKey) private var cardsRaw = DashboardLayout.defaultCards
    @AppStorage(DashboardLayout.strengthExerciseKey) private var strengthExercise = ""
    @State private var showCustomize = false
    /// Geöffnete Großansicht. Jede Kachel lässt sich antippen (Joshi, 02.11.2026).
    @State private var detail: StatPresentation?
    @Namespace private var statZoom
    private let tracker = ActivityQuestTracker.shared

    var body: some View {
        let engine = ProgressCache.shared.engine(workouts: workouts, weeklyGoal: weeklyGoal)
        let doneThisWeek = engine.fullTrainingsThisWeek
        let remaining = max(0, weeklyGoal - doneThisWeek)
        let comeback = engine.comeback
        let smallTiles = DashboardLayout.smallTiles(from: smallTilesRaw)

        NavigationStack {
            ZStack {
                GlowBackground()
                ScrollView {
                    // Raster B1 (Design-Canvas „Raster B · andere Kennzahlen“, gewählt am 26.10.2026):
                    // Woche als großes Quadrat, daneben zwei kleine Kacheln, darunter die gewählten Karten.
                    VStack(alignment: .leading, spacing: 12) {
                        header

                        if let comeback {
                            ComebackDashboard(status: comeback, engine: engine)
                        } else {
                            Text(workouts.isEmpty ? starterHeadline : headline(remaining: remaining))
                                // Mit Begrüßung darüber eine Stufe kleiner, damit nicht zwei gleich große Titel stehen.
                                .font(AppFont.title(displayName.isEmpty ? 26 : 22))
                                .foregroundStyle(Theme.fg)
                                .fixedSize(horizontal: false, vertical: true)

                            BentoLayout(spacing: 10) {
                                weekTile(engine: engine, done: doneThisWeek)
                                    .statExpandable(.week, in: statZoom, selection: $detail)
                                smallTile(smallTiles[0], engine: engine)
                                smallTile(smallTiles[1], engine: engine)
                            }
                        }

                        if let suggestion = todaySuggestion(engine: engine) {
                            TodaySuggestionCard(template: suggestion) {
                                let workout = WorkoutBuilder.makeWorkout(title: suggestion.name, names: suggestion.exerciseNames, history: workouts, context: context)
                                coordinator.startDirectly(workout)
                            }
                        }

                        // Vor dem ersten Training: Startschritte statt leerer Karten (Joshi, 27.10.2026,
                        // „nicht bei null anfangen“). Ersetzt die frühere Karte „So sammelst du XP“.
                        if workouts.isEmpty {
                            starterCard(engine: engine)
                        }

                        ForEach(DashboardLayout.cards(from: cardsRaw)) { card in
                            dashboardCard(card, engine: engine)
                        }

                        Button {
                            Haptics.tap()
                            showCustomize = true
                        } label: {
                            Label(L("Heute anpassen", "Customize Today"), systemImage: "slider.horizontal.3")
                                .font(.system(size: 14, weight: .bold))
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(Theme.muted)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 12)
                }
                .scrollIndicators(.hidden)
                .tabContentEntrance()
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
            // Cardio und Schritte prüfen: beim Öffnen und jedes Mal, wenn die App wieder nach vorn kommt.
            .task { await tracker.refresh() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Task { await tracker.refresh() } }
            }
            .sheet(isPresented: $showCardioLog) {
                CardioLogSheet()
            }
            .sheet(isPresented: $showCustomize) {
                DashboardCustomizeView(trackedExercises: engine.trackedExercises)
            }
            .sheet(item: $detail) { presentation in
                StatDetailView(stat: presentation.stat, engine: engine)
                    .statZoomDestination(sourceID: presentation.sourceID, in: statZoom)
            }
        }
    }

    private var displayName: String { UserProfile.display(userName) }

    /// Vorlage des Tages (`WeeklyPlan`), nur ein Vorschlag. Weg, wenn ein Training läuft oder heute
    /// schon ein volles geschafft ist. Wer ihn ignoriert, sieht morgen einfach den nächsten.
    private func todaySuggestion(engine: ProgressEngine) -> WorkoutTemplate? {
        let today = engine.calendar.startOfDay(for: engine.now)
        guard running.isEmpty, !engine.fullTrainingDays(inWeekOf: engine.currentWeekStart).contains(today) else { return nil }
        return WeeklyPlan.template(forWeekday: engine.todayIndex, raw: planRaw, in: templates)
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
            VStack(alignment: .leading, spacing: 1) {
                if !displayName.isEmpty {
                    Text(verbatim: "Hey \(displayName)")
                        .font(AppFont.title(32))
                        .foregroundStyle(Theme.fg)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                Text(Fmt.longDay(.now))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            Spacer()
            SettingsButton()
        }
    }

    /// Breite Karte aus der eigenen Auswahl. Quests sind keine Statistik und öffnen deshalb keine Großansicht.
    @ViewBuilder
    private func dashboardCard(_ card: DashboardCard, engine: ProgressEngine) -> some View {
        switch card {
        case .strength:
            strengthCard(engine: engine)
        case .volume:
            volumeCard(engine: engine)
                .statExpandable(.volume, source: "card-volume", in: statZoom, selection: $detail)
        case .calendar:
            TrainingHeatmap(engine: engine)
                .glassCard(padding: 14)
                .statExpandable(.calendar, source: "card-calendar", in: statZoom, selection: $detail)
        case .muscles:
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: L("Muskelbalance", "Muscle balance"), detail: L("Arbeitssätze · Ziel \(MuscleBalanceList.target)", "Working sets · goal \(MuscleBalanceList.target)"))
                MuscleBalanceList(sets: engine.muscleSetsThisWeek)
            }
            .glassCard(padding: 14)
            .statExpandable(.muscles, source: "card-muscles", in: statZoom, selection: $detail)
        case .quests:
            questCard(quests: engine.quests, engine: engine)
        }
    }

    /// Wochenvolumen als schmaler Verlauf über 8 Wochen, wie die Kraftkurve.
    private func volumeCard(engine: ProgressEngine) -> some View {
        let weeks = engine.weeklyVolumes(weeks: 8)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(L("Volumen", "Volume"))
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(Theme.fg)
                Spacer(minLength: 4)
                Text(Fmt.tons(engine.volumeThisWeek))
                    .font(AppFont.number(22))
                    .foregroundStyle(Theme.fg)
                Text(L("diese Woche", "this week"))
                    .font(AppFont.label)
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
            }
            Chart(weeks) { week in
                AreaMark(x: .value("Woche", week.weekStart), y: .value("Volumen", week.value / 1000))
                    .foregroundStyle(LinearGradient(colors: [Theme.teal.opacity(0.26), Theme.teal.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.catmullRom)
                LineMark(x: .value("Woche", week.weekStart), y: .value("Volumen", week.value / 1000))
                    .foregroundStyle(Theme.teal)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.catmullRom)
            }
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .frame(height: 48)
            .accessibilityLabel(L("Volumen der letzten 8 Wochen", "Volume, last 8 weeks"))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: 14)
    }

    // MARK: Kacheln

    /// Nur vor dem ersten Training: wofür es XP gibt. Werte kommen aus `XP`, damit sie nie veralten.
    // MARK: Startschritte

    /// Startschritte, die gerade zählen. Apple Health nur, wenn die App es überhaupt nutzen kann.
    private var starterSteps: [StarterStep] {
        tracker.healthAvailable ? [.intro, .goal, .health, .firstWorkout] : [.intro, .goal, .firstWorkout]
    }

    private func starterDone(_ step: StarterStep) -> Bool {
        step == .firstWorkout ? !workouts.isEmpty : step.isDone
    }

    private var starterHeadline: String {
        let done = starterSteps.filter(starterDone).count
        return L("\(done) von \(starterSteps.count) Startschritten geschafft", "\(done) of \(starterSteps.count) starter steps done")
    }

    /// Checkliste der Startschritte mit Level-Balken. Der Balken ist nach der Einführung schon gefüllt,
    /// damit sich der Anfang nach Fortschritt anfühlt und nicht nach null.
    private func starterCard(engine: ProgressEngine) -> some View {
        let level = engine.level
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Level \(level.level)")
                        .font(AppFont.number(24))
                        .foregroundStyle(Theme.violet)
                    Spacer()
                    Text("\(Fmt.int(level.into)) / \(Fmt.int(level.needed)) XP")
                        .font(AppFont.label)
                        .foregroundStyle(Theme.muted)
                        .monospacedDigit()
                }
                ProgressBar(value: Double(level.into) / Double(max(level.needed, 1)), color: Theme.violet, height: 10)
            }
            .accessibilityElement(children: .combine)

            ForEach(starterSteps) { step in
                starterRow(step)
            }

            Text(L("Wofür es sonst XP gibt: im Tab „Erfolge“ aufs Level tippen.",
                   "What else earns XP: tap your level in the Awards tab."))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: 16)
    }

    @ViewBuilder
    private func starterRow(_ step: StarterStep) -> some View {
        let done = starterDone(step)
        HStack(spacing: 10) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(done ? Theme.good : Theme.trackStrong)
                .accessibilityHidden(true)
            Text(step == .firstWorkout && !done ? L("Erstes Training starten", "Start your first workout") : step.title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(done ? Theme.muted : Theme.fg)
            Spacer(minLength: 4)
            if step == .health && !done {
                Button {
                    Haptics.tap()
                    Task { await tracker.connectHealth() }
                } label: {
                    Text(L("Verbinden", "Connect"))
                        .font(.system(size: 14, weight: .bold))
                        .frame(minHeight: 44)
                        .padding(.horizontal, 6)
                }
                .buttonStyle(.bordered)
                .tint(Theme.teal)
            } else if step.xp > 0 {
                Text("+\(step.xp)")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundStyle(done ? Theme.muted : Theme.violet)
            }
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
        .accessibilityValue(done ? L("erledigt", "done") : L("offen", "open"))
    }


    /// Großes Quadrat: Trainings dieser Woche mit Wochentagen.
    private func weekTile(engine: ProgressEngine, done: Int) -> some View {
        let trained = engine.trainedWeekdaysThisWeek
        let today = engine.todayIndex
        let letters = AppLanguage.isEnglish ? ["M", "T", "W", "T", "F", "S", "S"] : ["M", "D", "M", "D", "F", "S", "S"]

        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(done)")
                        .font(AppFont.number(76))
                        .foregroundStyle(Theme.fg)
                    Text("/ \(weeklyGoal)")
                        .font(AppFont.number(34))
                        .foregroundStyle(Theme.muted)
                }
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                Text(L("Trainings diese Woche", "workouts this week"))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L("\(done) von \(weeklyGoal) Trainings diese Woche", "\(done) of \(weeklyGoal) workouts this week"))

            Spacer(minLength: 8)

            ProgressBar(value: Double(done) / Double(max(weeklyGoal, 1)), color: Theme.ember, height: 10)

            Spacer(minLength: 8)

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
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .liquidGlass(in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    @ViewBuilder
    private func dayDot(trained: Bool, isToday: Bool) -> some View {
        if trained {
            Circle().fill(Theme.ember).frame(width: 12, height: 12)
        } else if isToday {
            Circle().strokeBorder(Theme.ember, style: StrokeStyle(lineWidth: 2, dash: [3, 2])).frame(width: 12, height: 12)
        } else {
            Circle().fill(Theme.track).frame(width: 12, height: 12)
        }
    }

    /// Kleines Quadrat: Symbol oben, Zahl und Beschriftung unten.
    private func smallTile<Icon: View>(value: String, label: String, accessibility: String, @ViewBuilder icon: () -> Icon) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            icon()
            Spacer(minLength: 4)
            Text(value)
                .font(AppFont.number(36))
                .foregroundStyle(Theme.fg)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.muted)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .liquidGlass(in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibility)
    }

    /// Eine der zwei wählbaren Kacheln. `source` trennt sie vom gleichen Inhalt als breite Karte (Zoom).
    private func smallTile(_ tile: DashboardSmallTile, engine: ProgressEngine) -> some View {
        smallTileContent(tile, engine: engine)
            .statExpandable(smallTileDetail(tile), source: "tile-\(tile.rawValue)", in: statZoom, selection: $detail)
    }

    private func smallTileDetail(_ tile: DashboardSmallTile) -> StatDetail {
        switch tile {
        case .streak: return .streak
        case .records: return .records
        case .averageWorkouts: return .week
        case .volume: return .volume
        case .sets: return .sets
        case .trainingDays: return .calendar
        }
    }

    @ViewBuilder
    private func smallTileContent(_ tile: DashboardSmallTile, engine: ProgressEngine) -> some View {
        switch tile {
        case .streak:
            let streak = engine.streakWeeks
            smallTile(
                value: "\(streak)",
                label: streak == 1 ? L("Woche Streak", "week streak") : L("Wochen Streak", "weeks streak"),
                accessibility: L("Streak: \(streak) Wochen in Folge", "Streak: \(streak) weeks in a row")
            ) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(LinearGradient(colors: [Theme.gold, Theme.ember], startPoint: .top, endPoint: .bottom))
            }
        case .records:
            let records = engine.recordsThisWeek
            smallTile(
                value: "\(records)",
                label: records == 1 ? L("Rekord diese Woche", "record this week") : L("Rekorde diese Woche", "records this week"),
                accessibility: L("\(records) Rekorde diese Woche", "\(records) records this week")
            ) {
                tileSymbol("trophy.fill", color: Theme.gold)
            }
        case .averageWorkouts:
            let average = Fmt.decimal(engine.averageWorkoutsPerWeek)
            smallTile(
                value: average,
                label: L("Ø Trainings pro Woche", "avg. workouts a week"),
                accessibility: L("Im Schnitt \(average) Trainings pro Woche", "\(average) workouts a week on average")
            ) {
                tileSymbol("chart.bar.fill", color: Theme.teal)
            }
        case .volume:
            let volume = Fmt.tons(engine.volumeThisWeek)
            smallTile(
                value: volume,
                label: L("Volumen diese Woche", "volume this week"),
                accessibility: L("\(volume) Volumen diese Woche", "\(volume) volume this week")
            ) {
                tileSymbol("scalemass.fill", color: Theme.teal)
            }
        case .sets:
            let sets = engine.doneSetsThisWeek
            smallTile(
                value: "\(sets)",
                label: sets == 1 ? L("Satz diese Woche", "set this week") : L("Sätze diese Woche", "sets this week"),
                accessibility: L("\(sets) Sätze diese Woche", "\(sets) sets this week")
            ) {
                tileSymbol("checklist", color: Theme.teal)
            }
        case .trainingDays:
            let days = engine.trainingDaysThisMonth
            smallTile(
                value: "\(days)",
                label: days == 1 ? L("Trainingstag im Monat", "training day this month") : L("Trainingstage im Monat", "training days this month"),
                accessibility: L("\(days) Trainingstage in diesem Monat", "\(days) training days this month")
            ) {
                tileSymbol("calendar", color: Theme.ember)
            }
        }
    }

    private func tileSymbol(_ name: String, color: Color) -> some View {
        Image(systemName: name)
            .font(.system(size: 20, weight: .bold))
            .foregroundStyle(color)
    }

    /// Breite Kachel: geschätztes Maximum über 8 Wochen, von der gewählten oder der häufigsten Übung.
    @ViewBuilder
    private func strengthCard(engine: ProgressEngine) -> some View {
        let tracked = engine.trackedExercises
        let isChosen = tracked.contains(strengthExercise)
        let exercise: String? = isChosen ? strengthExercise : tracked.first
        let series = exercise.map { engine.e1RMSeries(exercise: $0, weeks: 8) } ?? []

        VStack(alignment: .leading, spacing: 10) {
            if let exercise, series.count >= 2, let first = series.first?.value, let last = series.last?.value {
                let diff = last - first
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(Names.show(exercise))
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundStyle(Theme.fg)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(Fmt.kg(last) + " kg")
                        .font(AppFont.number(22))
                        .foregroundStyle(Theme.fg)
                    Text(L("geschätztes Maximum", "estimated max"))
                        .font(AppFont.label)
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }
                Chart(series) { week in
                    AreaMark(x: .value("Woche", week.weekStart), y: .value("kg", week.value))
                        .foregroundStyle(LinearGradient(colors: [Theme.violet.opacity(0.26), Theme.violet.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.catmullRom)
                    LineMark(x: .value("Woche", week.weekStart), y: .value("kg", week.value))
                        .foregroundStyle(Theme.violet)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                        .interpolationMethod(.catmullRom)
                }
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: 48)
                .accessibilityLabel(L("Geschätztes Maximum \(Names.show(exercise)), letzte 8 Wochen", "Estimated max \(Names.show(exercise)), last 8 weeks"))
                Text(strengthCaption(diff: diff, isChosen: isChosen))
                    .font(AppFont.label)
                    .foregroundStyle(Theme.muted)
            } else {
                Text(isChosen ? Names.show(strengthExercise) : L("Kraftkurve", "Strength curve"))
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(Theme.fg)
                Text(isChosen
                     ? L("Für diese Übung gibt es in den letzten 8 Wochen noch zu wenige Trainings.",
                         "There aren't enough workouts for this exercise in the last 8 weeks yet.")
                     : L("Nach ein paar Trainings mit Gewicht siehst du hier, wie sich deine häufigste Übung entwickelt.",
                         "After a few weighted workouts you'll see how your most frequent exercise develops."))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: 14)
        .statExpandable(.strength(exercise), source: "card-strength", in: statZoom, selection: $detail)
    }

    /// Den Zusatz „deine häufigste Übung“ gibt es nur, wenn die Übung nicht selbst gewählt ist.
    private func strengthCaption(diff: Double, isChosen: Bool) -> String {
        if isChosen {
            if diff >= 0.5 { return L("+\(Fmt.kg(diff)) kg in 8 Wochen", "+\(Fmt.kg(diff)) kg in 8 weeks") }
            if diff <= -0.5 { return L("\(Fmt.kg(diff)) kg in 8 Wochen", "\(Fmt.kg(diff)) kg in 8 weeks") }
            return L("Stabil in den letzten 8 Wochen", "Steady over the last 8 weeks")
        }
        if diff >= 0.5 {
            return L("+\(Fmt.kg(diff)) kg in 8 Wochen, deine häufigste Übung", "+\(Fmt.kg(diff)) kg in 8 weeks, your most frequent exercise")
        }
        if diff <= -0.5 {
            return L("\(Fmt.kg(diff)) kg in 8 Wochen, deine häufigste Übung", "\(Fmt.kg(diff)) kg in 8 weeks, your most frequent exercise")
        }
        return L("Stabil in den letzten 8 Wochen, deine häufigste Übung", "Steady over the last 8 weeks, your most frequent exercise")
    }

    // MARK: Quests

    /// Drei Quests pro Woche (Joshi, 27.10.2026): „Früher Start“ aus dem Training, dazu Cardio und
    /// Schritte außerhalb des Gyms. Cardio antippen öffnet den Eintrag, ohne Apple Health gibt es
    /// einen Knopf zum Verbinden.
    private func questCard(quests: [Quest], engine: ProgressEngine) -> some View {
        let activity: [Quest] = ActivityQuest.allCases.map { quest in
            Quest(id: quest.rawValue, title: quest.title, xp: quest.xp,
                  done: engine.isActivityQuestDone(quest),
                  progress: tracker.progress(quest), target: quest.target)
        }
        let all = quests + activity
        return VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: L("Wochen-Quests", "Weekly quests"), detail: L("\(all.filter(\.done).count) von \(all.count)", "\(all.filter(\.done).count) of \(all.count)"))
            ForEach(quests) { quest in
                questRow(quest)
            }
            ForEach(activity) { quest in
                if quest.id == ActivityQuest.cardio.rawValue {
                    Button {
                        Haptics.tap()
                        showCardioLog = true
                    } label: {
                        questRow(quest, trailingSymbol: "plus.circle.fill")
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(L("Cardio eintragen", "Log cardio"))
                } else {
                    questRow(quest)
                }
            }
            healthHint
        }
        .glassCard(padding: 16)
    }

    private func questRow(_ quest: Quest, trailingSymbol: String? = nil) -> some View {
        HStack(spacing: 10) {
            questBadge(quest)
            Text(quest.title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(quest.done || quest.expired ? Theme.muted : Theme.fg)
                .strikethrough(quest.done)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Text("+\(quest.xp)")
                .font(.system(size: 13, weight: .heavy))
                .foregroundStyle(quest.expired ? Theme.muted : Theme.violet)
            if let trailingSymbol {
                Image(systemName: trailingSymbol)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Theme.teal)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(quest.title)
        .accessibilityValue(questValue(quest))
    }

    private func questValue(_ quest: Quest) -> String {
        if quest.done { return L("erledigt, \(quest.xp) XP", "done, \(quest.xp) XP") }
        if quest.expired { return L("diese Woche nicht mehr möglich", "no longer possible this week") }
        return L("\(quest.progress) von \(quest.target), \(quest.xp) XP", "\(quest.progress) of \(quest.target), \(quest.xp) XP")
    }

    /// Hinweis unter den Quests, je nachdem ob Apple Health verbunden werden kann.
    @ViewBuilder
    private var healthHint: some View {
        if !tracker.healthAvailable {
            Text(L("Schritte zählen über Apple Health. Das kommt in einem späteren Update, Cardio kannst du schon selbst eintragen.",
                   "Steps are counted via Apple Health. That comes in a later update, you can already log cardio yourself."))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        } else if tracker.healthFailed {
            Text(L("Apple Health ließ sich nicht verbinden. Cardio kannst du selbst eintragen.",
                   "Couldn't connect Apple Health. You can log cardio yourself."))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.goldInk)
                .fixedSize(horizontal: false, vertical: true)
        } else if !tracker.healthConnected {
            VStack(alignment: .leading, spacing: 8) {
                Text(L("Mit Apple Health zählen Schritte und Cardio von deiner Uhr automatisch. Die Daten bleiben auf deinem iPhone.",
                       "With Apple Health, steps and cardio from your watch count automatically. The data stays on your iPhone."))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    Haptics.tap()
                    Task { await tracker.connectHealth() }
                } label: {
                    Label(L("Apple Health verbinden", "Connect Apple Health"), systemImage: "heart.fill")
                        .font(.system(size: 14, weight: .bold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .tint(Theme.teal)
            }
        }
    }

    /// Erledigt: Häkchen. Offen: Fortschritt wie „4/6“. Bewusst keine leere Checkbox,
    /// weil Quests sich automatisch erfüllen und nicht angetippt werden.
    @ViewBuilder
    private func questBadge(_ quest: Quest) -> some View {
        let shape = Capsule()
        if quest.expired {
            Image(systemName: "minus")
                .font(.system(size: 12, weight: .heavy))
                .foregroundStyle(Theme.muted)
                .frame(width: 38, height: 24)
                .background(shape.fill(Theme.track))
        } else if quest.done {
            Image(systemName: "checkmark")
                .font(.system(size: 12, weight: .heavy))
                .foregroundStyle(Theme.bg)
                .frame(width: 38, height: 24)
                .background(shape.fill(Theme.teal))
        } else {
            Text("\(quest.progress)/\(quest.target)")
                .font(AppFont.number(15))
                .monospacedDigit()
                .foregroundStyle(Theme.teal)
                .frame(width: 38, height: 24)
                .background(shape.fill(Theme.tealSoft))
        }
    }
}

/// Bento-Raster: erstes Element als großes Quadrat (2×2), die nächsten zwei als kleine Quadrate rechts daneben.
/// Breite der kleinen Quadrate = (Gesamtbreite − 2 × Abstand) / 3.
// Eigenes SwiftUI-Layout: misst die Breite einmal und platziert die drei Kacheln fest.
// Weitere Kacheln bekommen Größe null und sind unsichtbar.
struct BentoLayout: Layout {
    var spacing: CGFloat = 10

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 358
        let cell = max((width - 2 * spacing) / 3, 0)
        return CGSize(width: width, height: 2 * cell + spacing)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let cell = max((bounds.width - 2 * spacing) / 3, 0)
        let big = 2 * cell + spacing
        for (index, subview) in subviews.enumerated() {
            switch index {
            case 0:
                subview.place(at: CGPoint(x: bounds.minX, y: bounds.minY), proposal: ProposedViewSize(width: big, height: big))
            case 1:
                subview.place(at: CGPoint(x: bounds.minX + big + spacing, y: bounds.minY), proposal: ProposedViewSize(width: cell, height: cell))
            case 2:
                subview.place(at: CGPoint(x: bounds.minX + big + spacing, y: bounds.minY + cell + spacing), proposal: ProposedViewSize(width: cell, height: cell))
            default:
                // Mehr als drei Kacheln sieht das Raster nicht vor.
                subview.place(at: CGPoint(x: bounds.minX, y: bounds.minY), proposal: .zero)
            }
        }
    }
}
