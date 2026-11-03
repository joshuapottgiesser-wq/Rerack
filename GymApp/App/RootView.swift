//
//  RootView.swift
//
//  Oberste Ansicht: die Tabs (Heute, Statistik, Verlauf, Erfolge, Community) plus alle Fenster,
//  die von überall aus aufgehen können (Einstellungen, Training starten, laufendes Training).
//  `WorkoutCoordinator` hält fest, welches dieser Fenster gerade offen ist.
//

import SwiftUI
import SwiftData
import Observation

/// Steuert, welcher Workout-Ablauf und welche Sheets gerade offen sind.
@Observable
final class WorkoutCoordinator {
    var showStart = false
    var showSettings = false
    var activeWorkout: Workout?
    // „Training fortsetzen“ öffnet seit 30.10.2026 immer die Übersicht: Minimieren geht nur noch aus der
    // Übersicht (erst Lift-Fenster wegwischen, dann das Training). Vorher sprang es zurück ins Lift-Fenster.
    /// Training, das geöffnet wird, sobald das Start-Fenster zu ist.
    private var pendingWorkout: Workout?

    /// Start-Fenster ohne Animation schließen und das Training öffnen, sobald es weg ist.
    /// Vorher: Start-Fenster animiert schließen, dann fest 0,35 s warten, dann erst das Training.
    /// Das hat sich träge angefühlt (Joshi, 26.10.2026).
    // Ablauf beim Start: StartWorkoutSheet ruft `begin` → Fenster schließt ohne Animation →
    // `onDismiss` in RootView ruft `presentPending` → das Training öffnet als großes Fenster.
    // Zwei Fenster gleichzeitig zu öffnen verbietet SwiftUI, deshalb dieser Umweg.
    func begin(_ workout: Workout) {
        pendingWorkout = workout
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            showStart = false
        }
    }

    /// Training direkt öffnen, wenn gar kein Start-Fenster offen ist (Tagesvorschlag im Heute-Tab).
    func startDirectly(_ workout: Workout) {
        activeWorkout = workout
        TrainingSession.started(at: workout.startedAt)
        Task { await CrewService.shared.publishLiveStatus() }
    }

    /// Wird aufgerufen, wenn das Start-Fenster geschlossen ist.
    func presentPending() {
        guard let workout = pendingWorkout else { return }
        pendingWorkout = nil
        activeWorkout = workout
        // Training läuft: für die Kurzbefehl-Aktion „Läuft ein Rerack-Training?“ (Instagram umleiten).
        TrainingSession.started(at: workout.startedAt)
        Task { await CrewService.shared.publishLiveStatus() }
    }

    /// Train Together: Training von außen öffnen, wenn eine Sitzung ankommt oder aus dem Community-Tab.
    /// Ist ein anderes Fenster offen, öffnet sich das Training erst, wenn es zu ist (`presentPending`).
    func present(_ workout: Workout) {
        guard activeWorkout == nil else { return }
        pendingWorkout = workout
        if showStart || showSettings {
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                showStart = false
                showSettings = false
            }
        } else {
            presentPending()
        }
    }

    func close() {
        activeWorkout = nil
    }
}

struct RootView: View {
    @State private var coordinator = WorkoutCoordinator()
    @AppStorage(AppLanguage.storageKey) private var language = AppLanguage.system.rawValue
    @AppStorage(AppAppearance.storageKey) private var appearance = AppAppearance.defaultValue.rawValue
    @AppStorage(AppPalette.storageKey) private var palette = AppPalette.ember.rawValue
    @AppStorage(OnboardingView.doneKey) private var onboardingDone = false
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @State private var showOnboarding = false
    @State private var tab: AppTab = .today
    /// +1, wenn der neue Tab rechts vom alten liegt, −1 links davon. Steuert die Richtung des Übergangs.
    @State private var tabDirection: CGFloat = 1

    /// Setzt die Richtung im selben Schritt wie den neuen Tab, damit der neue Tab sie beim Erscheinen schon kennt.
    private var tabSelection: Binding<AppTab> {
        Binding(
            get: { tab },
            set: { new in
                tabDirection = new.rawValue >= tab.rawValue ? 1 : -1
                tab = new
            }
        )
    }

    var body: some View {
        @Bindable var coordinator = coordinator

        ZStack {
            TabView(selection: tabSelection) {
                DashboardView()
                    .tabItem { Label(L("Heute", "Today"), systemImage: "house.fill") }
                    .tag(AppTab.today)
                StatsView()
                    .tabItem { Label(L("Statistik", "Stats"), systemImage: "chart.bar.fill") }
                    .tag(AppTab.stats)
                HistoryView()
                    .tabItem { Label(L("Verlauf", "History"), systemImage: "clock.fill") }
                    .tag(AppTab.history)
                AchievementsView()
                    .tabItem { Label(L("Erfolge", "Awards"), systemImage: "star.fill") }
                    .tag(AppTab.awards)
                CommunityView()
                    .tabItem { Label("Community", systemImage: "person.2.fill") }
                    .tag(AppTab.community)
            }
            // Richtung für den Übergang der Tab-Inhalte (`tabContentEntrance`).
            .environment(\.tabDirection, tabDirection)
            // Bei Sprach- oder Palettenwechsel alle Bildschirme neu aufbauen.
            .id(language + palette)
        }
        .tint(Theme.ember)
        .environment(coordinator)
        .environment(\.locale, AppLanguage.locale)
        .preferredColorScheme((AppAppearance(rawValue: appearance) ?? .defaultValue).colorScheme)
        // Startbildschirm beim allerersten Öffnen. Wer schon Trainings hat (z. B. nach einem Update),
        // bekommt ihn nicht, sondern wird still als „eingeführt“ markiert.
        // Laufendes Training für die Kurzbefehl-Aktion abgleichen und „Zurück ins Rerack-Training“ ausführen.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                syncTrainingSession()
                TogetherService.shared.sceneBecameActive()
                Task { await CrewService.shared.refreshIfHasCrews(minimumAge: 300) }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .rerackReturnToWorkout)) { _ in
            syncTrainingSession()
        }
        .task {
            // Rerack Pro: Käufe und Verlängerungen mitbekommen. Tut nichts, solange Pro ausgeschaltet ist.
            ProStore.shared.start()
            syncTrainingSession()
            guard !onboardingDone else { return }
            let count = (try? context.fetchCount(FetchDescriptor<Workout>())) ?? 0
            if count > 0 {
                onboardingDone = true
            } else {
                // Ohne Animation, damit das Dashboard nicht erst kurz aufblitzt.
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    showOnboarding = true
                }
            }
        }
        // Train Together: Sitzungen kommen jederzeit an, solange die App offen ist.
        .task {
            await TogetherService.shared.listen(context: context, coordinator: coordinator)
        }
        // Crews: Mitglieder sehen deinen Stand, sobald die App geöffnet ist. Ohne Crew passiert hier nichts.
        .task {
            CrewService.shared.configure(context: context)
            // Die App wurde über einen Crew-Link gestartet.
            if CrewService.shared.pendingInvite != nil { tab = .community }
            await CrewService.shared.refreshIfHasCrews()
        }
        // Einladung kommt im Community-Tab an, dort steht die Zustimmung.
        .onChange(of: CrewService.shared.pendingInvite != nil) { _, hasInvite in
            if hasInvite {
                coordinator.showSettings = false
                coordinator.showStart = false
                tab = .community
            }
        }
        .fullScreenCover(isPresented: $showOnboarding) {
            OnboardingView {
                showOnboarding = false
            }
            .environment(\.locale, AppLanguage.locale)
            .preferredColorScheme((AppAppearance(rawValue: appearance) ?? .defaultValue).colorScheme)
        }
        .sheet(isPresented: $coordinator.showSettings, onDismiss: { coordinator.presentPending() }) {
            SettingsView()
                .environment(coordinator)
        }
        .sheet(isPresented: $coordinator.showStart, onDismiss: { coordinator.presentPending() }) {
            StartWorkoutSheet()
                .environment(coordinator)
        }
        // Laufendes Training als großes Fenster statt Vollbild: Nach unten wischen minimiert es
        // (Joshi, 26.10.2026). Das Training läuft weiter, „Training fortsetzen“ holt es zurück.
        .sheet(item: $coordinator.activeWorkout) { workout in
            WorkoutFlowView(workout: workout)
                .environment(coordinator)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
    }

    /// Gleicht `TrainingSession` mit der Datenbank ab und öffnet bei Bedarf das laufende Training.
    private func syncTrainingSession() {
        var descriptor = FetchDescriptor<Workout>(
            predicate: #Predicate<Workout> { $0.finishedAt == nil },
            sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        let running = (try? context.fetch(descriptor))?.first
        TrainingSession.sync(runningSince: running?.startedAt)

        guard TrainingSession.consumeReturnRequest(), let running else { return }
        // Nur öffnen, wenn gerade kein anderes Fenster offen ist. SwiftUI kann nicht zwei Fenster stapeln.
        if coordinator.activeWorkout == nil && !coordinator.showStart && !coordinator.showSettings {
            coordinator.activeWorkout = running
            Haptics.tap()
        }
    }
}

/// Die Tabs in ihrer Reihenfolge von links nach rechts (für die Richtung des Übergangs).
enum AppTab: Int, Hashable {
    case today, stats, history, awards, community
}

/// Übergang beim Tab-Wechsel. **Zurzeit aus** (`enabled = false`, Joshi, 28.10.2026: „immer noch abgehackt“).
/// Grund: Die native TabView tauscht den alten Tab sofort aus. Jede Animation betrifft nur den neuen Tab,
/// der alte verschwindet schlagartig. Dieses einseitige Ein- ohne Ausblenden wirkt abgehackt, egal wie kurz.
/// Ohne Animation wechselt der Tab sofort, wie in Apples eigenen Apps.
/// Ein echtes Überblenden ginge nur mit eigenem Tab-Container und eigener Tab-Leiste (iOS 26: `.glassEffect`).
/// Vorige Fassung (27.10.2026, 23:17): nur Inhalt, 10 pt aus der Tab-Richtung, 0,2 s easeOut.
struct TabContentEntrance: ViewModifier {
    /// Auf `true` setzen, um den Übergang wieder einzuschalten.
    static let enabled = false

    @Environment(\.tabDirection) private var direction
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    @State private var enterFrom: CGFloat = 1

    @ViewBuilder
    func body(content: Content) -> some View {
        if Self.enabled {
            animated(content)
        } else {
            content
        }
    }

    private func animated(_ content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(x: shown || reduceMotion ? 0 : 10 * enterFrom)
            .onAppear {
                enterFrom = direction
                withAnimation(.easeOut(duration: reduceMotion ? 0.15 : 0.2)) {
                    shown = true
                }
            }
            .onDisappear {
                shown = false
            }
    }
}

private struct TabDirectionKey: EnvironmentKey {
    static let defaultValue: CGFloat = 1
}

extension EnvironmentValues {
    /// +1, wenn der aktuelle Tab rechts vom vorigen liegt, −1 links davon.
    var tabDirection: CGFloat {
        get { self[TabDirectionKey.self] }
        set { self[TabDirectionKey.self] = newValue }
    }
}

extension View {
    /// Für den scrollbaren Inhalt eines Tabs, nicht für Hintergrund oder feste Knöpfe.
    func tabContentEntrance() -> some View {
        modifier(TabContentEntrance())
    }
}
