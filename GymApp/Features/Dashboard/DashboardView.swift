//
//  DashboardView.swift
//
//  Tab „Heute“ als Widget-Seite (Joshi, 03.11.2026): Jede Statistik ist ein Widget (`DashboardWidget`), das man
//  im Wackel-Modus hinzufügt, entfernt und verschiebt (`WidgetEditing.swift`). Gezeigt und berechnet wird nur,
//  was ausgewählt ist, Standard ist Wochen-Quadrat und Streak. Fest bleiben Begrüßung, Comeback, Vorschlag
//  des Tages, Startschritte und unten der Hauptbutton „Training starten“ bzw. „fortsetzen“.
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
    @AppStorage(DashboardLayout.widgetsKey) private var widgetsRaw = DashboardLayout.defaultWidgets
    @AppStorage(DashboardLayout.strengthExerciseKey) private var strengthExercise = ""
    /// Wackel-Modus: Widgets entfernen, verschieben, hinzufügen.
    @State private var isEditing = false
    @State private var showGallery = false
    /// Ziehen im Wackel-Modus wie auf dem Homescreen (Joshi, 05.11.2026).
    @State private var drag = WidgetDragModel()
    @GestureState private var reorderTouch = false
    @Namespace private var widgetGrid
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Geöffnete Großansicht. Jede Kachel lässt sich antippen (Joshi, 02.11.2026).
    @State private var detail: StatPresentation?
    @Namespace private var statZoom
    private let tracker = ActivityQuestTracker.shared

    var body: some View {
        let engine = ProgressCache.shared.engine(workouts: workouts, weeklyGoal: weeklyGoal)
        let doneThisWeek = engine.fullTrainingsThisWeek
        let remaining = max(0, weeklyGoal - doneThisWeek)
        let comeback = engine.comeback
        let widgets = DashboardLayout.widgets(from: widgetsRaw)
        // Hinweise nur rechnen, wenn überhaupt ein kleines Widget zu sehen ist.
        let highlights = widgets.contains { $0.size == .small } ? TileRelevance.highlights(engine: engine) : [:]

        NavigationStack {
            ZStack {
                GlowBackground()
                ScrollView {
                    // Reader innen, damit der Seiteninhalt nicht neu eingerückt werden muss. Nur fürs Mitscrollen beim Ziehen.
                    ScrollViewReader { proxy in
                    VStack(alignment: .leading, spacing: 12) {
                        if isEditing {
                            editBar(available: DashboardWidget.allCases.filter { !widgets.contains($0) })
                                .id(WidgetDragModel.topID)
                        } else {
                            header
                        }

                        if let comeback {
                            ComebackDashboard(status: comeback, engine: engine)
                        } else if !workouts.isEmpty && widgets.contains(.week) {
                            // Tipp des Tages statt „Noch X Trainings“ (Joshi, 05.11.2026): Das Wochen-Quadrat
                            // darunter zeigt den Stand schon. Ohne Quadrat bleibt der Satz unten als Ersatz.
                            dailyTip

                            if isRestDay(engine: engine, remaining: remaining) {
                                restDayLine
                            }
                        } else {
                            Text(workouts.isEmpty ? starterHeadline : headline(remaining: remaining))
                                // Mit Begrüßung darüber eine Stufe kleiner, damit nicht zwei gleich große Titel stehen.
                                .font(AppFont.title(displayName.isEmpty ? 26 : 22))
                                .foregroundStyle(Theme.fg)
                                .fixedSize(horizontal: false, vertical: true)

                            if isRestDay(engine: engine, remaining: remaining) {
                                restDayLine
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
                            starterCard
                        }

                        // Nur was ausgewählt ist, wird gezeichnet und damit auch berechnet.
                        ForEach(DashboardLayout.rows(widgets)) { row in
                            widgetRow(row, engine: engine, done: doneThisWeek, highlights: highlights)
                        }

                        if !isEditing {
                            Button {
                                Haptics.tap()
                                startEditing()
                            } label: {
                                Label(widgets.isEmpty ? L("Statistiken hinzufügen", "Add statistics") : L("Heute anpassen", "Customize Today"),
                                      systemImage: "slider.horizontal.3")
                                    .font(.system(size: 14, weight: .bold))
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(Theme.muted)
                        }
                    }
                    .coordinateSpace(.named(WidgetDragModel.contentSpace))
                    // Nur gemerkt, nicht beobachtet: ändert sich bei jedem Scroll-Schritt.
                    .onGeometryChange(for: CGPoint.self) { geometry in
                        geometry.frame(in: .named(WidgetDragModel.viewportSpace)).origin
                    } action: { origin in
                        drag.contentOrigin = origin
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 12)
                    // Nur im Wackel-Modus aktiv. Knöpfe in der Seite (−, Pfeile, +) gehen weiter vor.
                    .gesture(reorderGesture(proxy: proxy), including: isEditing ? .all : .subviews)
                    }
                }
                .coordinateSpace(.named(WidgetDragModel.viewportSpace))
                .onGeometryChange(for: CGFloat.self) { geometry in
                    geometry.size.height
                } action: { height in
                    drag.viewportHeight = height
                }
                .scrollDisabled(drag.isArmed)
                .onChange(of: reorderTouch) { _, touching in
                    if !touching { drag.finish() }
                }
                .overlay(alignment: .topLeading) {
                    if let lifted = drag.dragging {
                        LiftedWidget(model: drag) {
                            widgetView(lifted, engine: engine, done: doneThisWeek, highlights: highlights)
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .tabContentEntrance()
                // Hauptaktion immer erreichbar, fest über der Tab-Leiste. Der Inhalt scrollt dahinter
                // und bekommt automatisch genug Abstand, damit nichts verdeckt wird.
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if !isEditing {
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
            .sheet(isPresented: $showGallery) {
                WidgetGalleryView(available: DashboardWidget.allCases.filter { !widgets.contains($0) },
                                  trackedExercises: engine.trackedExercises) { widget in
                    withAnimation(.snappy) {
                        widgetsRaw = DashboardLayout.raw(widgets + [widget])
                    }
                }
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

    /// Heute kein Training und das Wochenziel ist auch ohne heute noch schaffbar: Pause ist Teil des Plans.
    private func isRestDay(engine: ProgressEngine, remaining: Int) -> Bool {
        let today = engine.todayIndex
        guard !workouts.isEmpty, !engine.trainedWeekdaysThisWeek.contains(today) else { return false }
        return remaining <= 6 - today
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
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.onAccent.opacity(0.16)))
            .accessibilityHidden(true)
    }

    private var restDayLine: some View {
        Text(L("Ruhetag. Deine Muskeln wachsen jetzt.", "Rest day. Your muscles are growing now."))
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(Theme.muted)
    }

    /// Tipp des Tages, wechselt um Mitternacht (`DailyTips`). Bewusst klein, die Hauptsache bleibt das Wochen-Quadrat.
    private var dailyTip: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "lightbulb.fill")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Theme.ember)
                .accessibilityHidden(true)
            Text(DailyTips.tip())
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.fg)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L("Tipp des Tages: ", "Tip of the day: ") + DailyTips.tip())
    }

    /// Oben: kleines Logo links, Einstellungen rechts, darunter Begrüßung und Datum (Joshi, 05.11.2026).
    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image("AppLogo")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 32, height: 32)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .accessibilityLabel(BuildInfo.appName)
                Spacer()
                SettingsButton()
            }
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
        }
    }

    // MARK: Widgets

    private func startEditing() {
        withAnimation(.snappy) { isEditing = true }
    }

    /// Leiste im Wackel-Modus statt der Begrüßung.
    private func editBar(available: [DashboardWidget]) -> some View {
        HStack(spacing: 12) {
            Button {
                Haptics.tap()
                showGallery = true
            } label: {
                Image(systemName: "plus")
            }
            .buttonStyle(IconCircleButtonStyle())
            .disabled(available.isEmpty)
            .opacity(available.isEmpty ? 0.35 : 1)
            .accessibilityLabel(L("Widget hinzufügen", "Add widget"))
            Spacer(minLength: 8)
            Text(L("Heute bearbeiten", "Edit Today"))
                .font(.system(size: 16, weight: .heavy))
                .foregroundStyle(Theme.fg)
            Spacer(minLength: 8)
            Button {
                Haptics.tap()
                withAnimation(.snappy) { isEditing = false }
            } label: {
                Text(L("Fertig", "Done"))
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(Theme.onAccent)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 44)
                    .background(Capsule().fill(Theme.ember))
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private func widgetRow(_ row: WidgetRow, engine: ProgressEngine, done: Int, highlights: [DashboardSmallTile: TileHighlight]) -> some View {
        switch row {
        case .bento(let big, let smalls):
            BentoLayout(spacing: 10) {
                editable(big) { widgetView(big, engine: engine, done: done, highlights: highlights) }
                ForEach(smalls) { small in
                    editable(small) { widgetView(small, engine: engine, done: done, highlights: highlights) }
                }
            }
        case .smalls(let smalls):
            // Ohne leere Plätze: Sind es weniger als drei, werden sie breiter (gleiche Höhe).
            TileRowLayout(spacing: 10) {
                ForEach(smalls) { small in
                    editable(small) { widgetView(small, engine: engine, done: done, highlights: highlights) }
                }
            }
        case .wide(let widget):
            editable(widget) { widgetView(widget, engine: engine, done: done, highlights: highlights) }
        }
    }

    private func editable<Content: View>(_ widget: DashboardWidget, @ViewBuilder content: () -> Content) -> some View {
        EditableWidget(
            widget: widget,
            isEditing: isEditing,
            isLifted: drag.dragging == widget,
            onEnterEdit: { startEditing() },
            onRemove: { remove(widget) },
            onFrame: { frame in drag.setFrame(frame, for: widget) },
            onMoveUp: neighborMove(widget, by: -1),
            onMoveDown: neighborMove(widget, by: 1),
            content: content
        )
        // Beim Umsortieren entstehen die Reihen neu. So gleiten die Widgets an ihren neuen Platz, statt zu überblenden.
        .matchedGeometryEffect(id: widget.rawValue, in: widgetGrid)
        // Ziel fürs Mitscrollen beim Ziehen.
        .id(widget.rawValue)
    }

    /// Kurz halten (0,2 s), dann ziehen. Ein schneller Wisch scrollt, weil das Halten dann nicht zustande kommt.
    private func reorderGesture(proxy: ScrollViewProxy) -> some Gesture {
        LongPressGesture(minimumDuration: 0.2)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .named(WidgetDragModel.viewportSpace)))
            .updating($reorderTouch) { _, touching, _ in
                touching = true
            }
            .onChanged { value in
                guard case .second(true, let dragValue) = value else { return }
                drag.arm()
                guard let dragValue else { return }
                drag.update(
                    location: dragValue.location,
                    start: dragValue.startLocation,
                    order: DashboardLayout.widgets(from: widgetsRaw),
                    commit: { list in
                        withAnimation(reduceMotion ? nil : .snappy) { widgetsRaw = DashboardLayout.raw(list) }
                    },
                    scroll: { id, anchor in
                        withAnimation(.easeInOut(duration: 0.3)) { proxy.scrollTo(id, anchor: anchor) }
                    }
                )
            }
            .onEnded { _ in
                drag.finish()
            }
    }

    /// Tauscht das Widget mit seinem Nachbarn. `nil`, wenn es schon ganz vorn bzw. hinten steht.
    private func neighborMove(_ widget: DashboardWidget, by offset: Int) -> (() -> Void)? {
        let widgets = DashboardLayout.widgets(from: widgetsRaw)
        guard let index = widgets.firstIndex(of: widget), widgets.indices.contains(index + offset) else { return nil }
        return {
            var list = DashboardLayout.widgets(from: widgetsRaw)
            guard let current = list.firstIndex(of: widget), list.indices.contains(current + offset) else { return }
            list.swapAt(current, current + offset)
            withAnimation(.snappy) { widgetsRaw = DashboardLayout.raw(list) }
        }
    }

    private func remove(_ widget: DashboardWidget) {
        let widgets = DashboardLayout.widgets(from: widgetsRaw).filter { $0 != widget }
        withAnimation(.snappy) { widgetsRaw = DashboardLayout.raw(widgets) }
    }

    /// Inhalt eines Widgets. Quests sind keine Statistik und öffnen deshalb keine Großansicht.
    @ViewBuilder
    private func widgetView(_ widget: DashboardWidget, engine: ProgressEngine, done: Int, highlights: [DashboardSmallTile: TileHighlight]) -> some View {
        switch widget {
        case .week:
            weekTile(engine: engine, done: done)
                .statExpandable(.week, in: statZoom, selection: $detail)
        case .streak, .records, .averageWorkouts, .volume, .sets, .trainingDays:
            if let tile = widget.smallTile {
                smallTile(tile, engine: engine, reason: highlights[tile]?.reason)
            }
        case .kilo:
            kiloCard(ProgressCache.shared.kiloClub(engine: engine))
        case .strength:
            strengthCard(engine: engine)
        case .volumeChart:
            volumeCard(engine: engine)
                .statExpandable(.volume, source: "card-volume", in: statZoom, selection: $detail)
        case .calendar:
            TrainingHeatmap(engine: engine)
                .glassCard(padding: 14)
                .statExpandable(.calendar, source: "card-calendar", in: statZoom, selection: $detail)
        case .muscles:
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: L("Muskelbalance", "Muscle balance"), detail: L("Arbeitssätze · Zielbereich", "Working sets · target range"))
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
            let yRange = ChartScale.range(weeks.map { $0.value / 1000 })
            Chart(weeks) { week in
                AreaMark(x: .value("Woche", week.weekStart),
                         yStart: .value("Volumen", yRange.lowerBound),
                         yEnd: .value("Volumen", ChartScale.lift(week.value / 1000, in: yRange)))
                    .foregroundStyle(LinearGradient(colors: [Theme.data.opacity(0.26), Theme.data.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.catmullRom)
                LineMark(x: .value("Woche", week.weekStart), y: .value("Volumen", ChartScale.lift(week.value / 1000, in: yRange)))
                    .foregroundStyle(Theme.data)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.catmullRom)
            }
            .chartYScale(domain: yRange)
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .frame(height: 48)
            .accessibilityLabel(L("Volumen der letzten 8 Wochen", "Volume, last 8 weeks"))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: 14)
    }

    // MARK: Kacheln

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

    /// Checkliste der Startschritte. Das Level bleibt seit 02.11.2026 im Tab „Erfolge“ (zu kindisch für Erfahrene).
    private var starterCard: some View {
        VStack(alignment: .leading, spacing: 12) {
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
                .tint(Theme.data)
            } else if step.xp > 0 {
                Text("+\(step.xp)")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundStyle(Theme.muted)
            }
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
        .accessibilityValue(done ? L("erledigt", "done") : L("offen", "open"))
    }


    // MARK: Kilo-Club

    /// Summe der geschätzten Maxima aus den drei Grundübungen: das 1RM-Ziel für erfahrene Lifter
    /// statt des Levels (Joshi, 02.11.2026). Stufen wie bei den Abzeichen.
    private func kiloCard(_ club: KiloClub) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: L("Kilo-Club", "Kilo club"), detail: L("geschätztes 1RM", "estimated 1RM"))
            if club.hasData {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(Fmt.kg(club.total) + " kg")
                        .font(AppFont.number(40))
                        .foregroundStyle(Theme.fg)
                        .monospacedDigit()
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(kiloCaption(club))
                        .font(AppFont.label)
                        .foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.trailing)
                }
                ProgressBar(value: club.progress, color: Theme.data, height: 6)
                    .accessibilityHidden(true)
                HStack(alignment: .top, spacing: 8) {
                    ForEach(club.lifts) { lift in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(lift.value.map { Fmt.kg($0) } ?? "–")
                                .font(AppFont.number(20))
                                .foregroundStyle(Theme.fg)
                                .monospacedDigit()
                            Text(Names.show(lift.name))
                                .font(AppFont.label)
                                .foregroundStyle(Theme.muted)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                    }
                }
            } else {
                Text(L("Trainiere Kniebeuge, Bankdrücken und Kreuzheben mit bis zu 10 Wdh., dann zählt hier die Summe deiner geschätzten Maxima.",
                       "Train squat, bench press and deadlift for up to 10 reps, and the sum of your estimated maxes counts here."))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: 14)
    }

    private func kiloCaption(_ club: KiloClub) -> String {
        guard let next = club.nextGoal else { return L("Höchste Stufe erreicht", "Top tier reached") }
        let gap = Fmt.kg(next - club.total)
        let goal = Fmt.int(Int(next))
        return L("noch \(gap) kg bis \(goal)", "\(gap) kg to \(goal)")
    }

    /// Großes Quadrat: Trainings dieser Woche mit Wochentagen.
    private func weekTile(engine: ProgressEngine, done: Int) -> some View {
        let trained = engine.trainedWeekdaysThisWeek
        let today = engine.todayIndex
        let letters = AppLanguage.isEnglish ? ["M", "T", "W", "T", "F", "S", "S"] : ["M", "D", "M", "D", "F", "S", "S"]

        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    CountUpNumber(value: Double(done), key: weekKey("done", engine), format: { Fmt.int(Int($0.rounded())) })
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
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassCard(radius: 24, padding: 16)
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

    /// Kleines Quadrat: Symbol und Grund oben, Zahl und Beschriftung unten.
    private func smallTile<Icon: View>(number: Double, key: String, format: @escaping (Double) -> String, label: String,
                                       accessibility: String, reason: String?, @ViewBuilder icon: () -> Icon) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                icon()
                Spacer(minLength: 2)
                if let reason {
                    Text(reason)
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundStyle(Theme.ember)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            Spacer(minLength: 4)
            CountUpNumber(value: number, key: key, format: format)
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
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassCard(radius: 22, padding: 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(reason.map { accessibility + ", " + $0 } ?? accessibility)
    }

    /// Schlüssel für `CountUpNumber`, je Woche eigener Wert, damit eine neue Woche nicht herunterzählt.
    private func weekKey(_ name: String, _ engine: ProgressEngine) -> String {
        "\(name)-\(Int(engine.currentWeekStart.timeIntervalSince1970))"
    }

    /// Eine der zwei wählbaren Kacheln. `source` trennt sie vom gleichen Inhalt als breite Karte (Zoom).
    private func smallTile(_ tile: DashboardSmallTile, engine: ProgressEngine, reason: String?) -> some View {
        smallTileContent(tile, engine: engine, reason: reason)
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
    private func smallTileContent(_ tile: DashboardSmallTile, engine: ProgressEngine, reason: String?) -> some View {
        switch tile {
        case .streak:
            let streak = engine.streakWeeks
            smallTile(
                number: Double(streak), key: "streak", format: { Fmt.int(Int($0.rounded())) },
                label: streak == 1 ? L("Woche Streak", "week streak") : L("Wochen Streak", "weeks streak"),
                accessibility: L("Streak: \(streak) Wochen in Folge", "Streak: \(streak) weeks in a row"),
                reason: reason
            ) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Theme.ember)
            }
        case .records:
            let records = engine.recordsThisWeek
            smallTile(
                number: Double(records), key: weekKey("records", engine), format: { Fmt.int(Int($0.rounded())) },
                label: records == 1 ? L("Rekord diese Woche", "record this week") : L("Rekorde diese Woche", "records this week"),
                accessibility: L("\(records) Rekorde diese Woche", "\(records) records this week"),
                reason: reason
            ) {
                tileSymbol("trophy.fill", color: Theme.gold)
            }
        case .averageWorkouts:
            let average = Fmt.decimal(engine.averageWorkoutsPerWeek)
            smallTile(
                number: engine.averageWorkoutsPerWeek, key: "average", format: { Fmt.decimal($0) },
                label: L("Ø Trainings pro Woche", "avg. workouts a week"),
                accessibility: L("Im Schnitt \(average) Trainings pro Woche", "\(average) workouts a week on average"),
                reason: reason
            ) {
                tileSymbol("chart.bar.fill", color: Theme.data)
            }
        case .volume:
            let volume = Fmt.tons(engine.volumeThisWeek)
            smallTile(
                number: engine.volumeThisWeek, key: weekKey("volume", engine), format: { Fmt.tons($0) },
                label: L("Volumen diese Woche", "volume this week"),
                accessibility: L("\(volume) Volumen diese Woche", "\(volume) volume this week"),
                reason: reason
            ) {
                tileSymbol("scalemass.fill", color: Theme.data)
            }
        case .sets:
            let sets = engine.doneSetsThisWeek
            smallTile(
                number: Double(sets), key: weekKey("sets", engine), format: { Fmt.int(Int($0.rounded())) },
                label: sets == 1 ? L("Satz diese Woche", "set this week") : L("Sätze diese Woche", "sets this week"),
                accessibility: L("\(sets) Sätze diese Woche", "\(sets) sets this week"),
                reason: reason
            ) {
                tileSymbol("checklist", color: Theme.data)
            }
        case .trainingDays:
            let days = engine.trainingDaysThisMonth
            smallTile(
                number: Double(days), key: "days-" + engine.now.formatted(.dateTime.year().month(.twoDigits)), format: { Fmt.int(Int($0.rounded())) },
                label: days == 1 ? L("Trainingstag im Monat", "training day this month") : L("Trainingstage im Monat", "training days this month"),
                accessibility: L("\(days) Trainingstage in diesem Monat", "\(days) training days this month"),
                reason: reason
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
                HStack(alignment: .center, spacing: 8) {
                    exerciseMenu(tracked: tracked, current: exercise)
                    Spacer(minLength: 4)
                    Text(Fmt.kg(last) + " kg")
                        .font(AppFont.number(22))
                        .foregroundStyle(Theme.fg)
                    Text(L("geschätztes Maximum", "estimated max"))
                        .font(AppFont.label)
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }
                let yRange = ChartScale.range(series.map { $0.value })
                Chart(series) { week in
                    AreaMark(x: .value("Woche", week.weekStart), yStart: .value("kg", yRange.lowerBound), yEnd: .value("kg", week.value))
                        .foregroundStyle(LinearGradient(colors: [Theme.data.opacity(0.26), Theme.data.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.catmullRom)
                    LineMark(x: .value("Woche", week.weekStart), y: .value("kg", week.value))
                        .foregroundStyle(Theme.data)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                        .interpolationMethod(.catmullRom)
                }
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .chartYScale(domain: yRange)
                .frame(height: 48)
                .accessibilityLabel(L("Geschätztes Maximum \(Names.show(exercise)), letzte 8 Wochen", "Estimated max \(Names.show(exercise)), last 8 weeks"))
                Text(strengthCaption(diff: diff, isChosen: isChosen))
                    .font(AppFont.label)
                    .foregroundStyle(Theme.muted)
            } else {
                if let exercise {
                    exerciseMenu(tracked: tracked, current: exercise)
                } else {
                    Text(L("Kraftkurve", "Strength curve"))
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundStyle(Theme.fg)
                }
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

    /// Übung der Kraftkurve direkt an der Karte wählen (Joshi, 03.11.2026). Der Knopf hat Vorrang vor dem Antippen
    /// der Karte, das die Großansicht öffnet.
    private func exerciseMenu(tracked: [String], current: String) -> some View {
        Menu {
            Picker(L("Übung", "Exercise"), selection: Binding(
                get: { tracked.contains(strengthExercise) ? strengthExercise : "" },
                set: { strengthExercise = $0 }
            )) {
                Text(L("Häufigste Übung", "Most frequent")).tag("")
                ForEach(tracked, id: \.self) { name in
                    Text(Names.show(name)).tag(name)
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(Names.show(current))
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(Theme.fg)
                    .lineLimit(1)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 11, weight: .heavy))
                    .foregroundStyle(Theme.muted)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(L("Übung der Kraftkurve: \(Names.show(current))", "Strength curve exercise: \(Names.show(current))"))
        .accessibilityHint(L("Andere Übung wählen", "Choose another exercise"))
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
                .foregroundStyle(Theme.muted)
            if let trailingSymbol {
                Image(systemName: trailingSymbol)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Theme.data)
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
                .tint(Theme.data)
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
                .foregroundStyle(Theme.onData)
                .frame(width: 38, height: 24)
                .background(shape.fill(Theme.data))
        } else {
            Text("\(quest.progress)/\(quest.target)")
                .font(AppFont.number(15))
                .monospacedDigit()
                .foregroundStyle(Theme.data)
                .frame(width: 38, height: 24)
                .background(shape.fill(Theme.dataSoft))
        }
    }
}

/// Bento-Raster: erstes Element als großes Quadrat (2×2), die nächsten zwei als kleine Quadrate rechts daneben.
/// Breite der kleinen Quadrate = (Gesamtbreite − 2 × Abstand) / 3. Mit nur einem kleinen Widget wird es rechts
/// doppelt so hoch, ohne kleines Widget nimmt das große die volle Breite (gleiche Höhe).
// Eigenes SwiftUI-Layout: misst die Breite einmal und platziert die Kacheln fest.
// Mehr als drei Kacheln bekommen Größe null und sind unsichtbar.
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
                let width = subviews.count == 1 ? bounds.width : big
                subview.place(at: CGPoint(x: bounds.minX, y: bounds.minY), proposal: ProposedViewSize(width: width, height: big))
            case 1:
                let height = subviews.count == 2 ? big : cell
                subview.place(at: CGPoint(x: bounds.minX + big + spacing, y: bounds.minY), proposal: ProposedViewSize(width: cell, height: height))
            case 2:
                subview.place(at: CGPoint(x: bounds.minX + big + spacing, y: bounds.minY + cell + spacing), proposal: ProposedViewSize(width: cell, height: cell))
            default:
                // Mehr als drei Kacheln sieht das Raster nicht vor.
                subview.place(at: CGPoint(x: bounds.minX, y: bounds.minY), proposal: .zero)
            }
        }
    }
}

/// Reihe kleiner Widgets ohne Lücken (Joshi, 05.11.2026): Höhe wie ein kleines Quadrat im Bento-Raster,
/// die Breite teilen sich die Widgets. Drei sind Quadrate, zwei halb so breit wie die Reihe, eins die volle Breite.
struct TileRowLayout: Layout {
    var spacing: CGFloat = 10

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 358
        return CGSize(width: width, height: max((width - 2 * spacing) / 3, 0))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard !subviews.isEmpty else { return }
        let height = max((bounds.width - 2 * spacing) / 3, 0)
        let count = CGFloat(subviews.count)
        let width = max((bounds.width - (count - 1) * spacing) / count, 0)
        for (index, subview) in subviews.enumerated() {
            let x = bounds.minX + CGFloat(index) * (width + spacing)
            subview.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: width, height: height))
        }
    }
}
