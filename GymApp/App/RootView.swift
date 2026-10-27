//
//  RootView.swift
//
//  Oberste Ansicht: die Tabs (Heute, Statistik, Verlauf, Erfolge, im Freundetest zusätzlich die
//  Community-Vorschau, siehe `FeatureFlags`) plus alle Fenster,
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
    /// Übung, die im Lift-Fenster offen war. Nach Minimieren und „Training fortsetzen“ geht es dort weiter
    /// statt in der Übersicht (Joshi, 26.10.2026). `nil`, sobald man zur Übersicht zurückgeht.
    /// Löst kein Neuzeichnen aus, wird nur beim Öffnen des Trainings gelesen.
    @ObservationIgnored var resumeItem: WorkoutExercise?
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
        resumeItem = nil
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            showStart = false
        }
    }

    /// Wird aufgerufen, wenn das Start-Fenster geschlossen ist.
    func presentPending() {
        guard let workout = pendingWorkout else { return }
        pendingWorkout = nil
        activeWorkout = workout
    }

    func close() {
        activeWorkout = nil
    }
}

struct RootView: View {
    @State private var coordinator = WorkoutCoordinator()
    @AppStorage(AppLanguage.storageKey) private var language = AppLanguage.system.rawValue
    @AppStorage(AppAppearance.storageKey) private var appearance = AppAppearance.system.rawValue
    @AppStorage(OnboardingView.doneKey) private var onboardingDone = false
    @Environment(\.modelContext) private var context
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
                    .modifier(TabEntrance(direction: tabDirection))
                    .tabItem { Label(L("Heute", "Today"), systemImage: "house.fill") }
                    .tag(AppTab.today)
                StatsView()
                    .modifier(TabEntrance(direction: tabDirection))
                    .tabItem { Label(L("Statistik", "Stats"), systemImage: "chart.bar.fill") }
                    .tag(AppTab.stats)
                HistoryView()
                    .modifier(TabEntrance(direction: tabDirection))
                    .tabItem { Label(L("Verlauf", "History"), systemImage: "clock.fill") }
                    .tag(AppTab.history)
                AchievementsView()
                    .modifier(TabEntrance(direction: tabDirection))
                    .tabItem { Label(L("Erfolge", "Awards"), systemImage: "star.fill") }
                    .tag(AppTab.awards)
                if FeatureFlags.communityTeaser {
                    CommunityTeaserView()
                        .modifier(TabEntrance(direction: tabDirection))
                        .tabItem { Label("Community", systemImage: "person.2.fill") }
                        .tag(AppTab.community)
                }
            }
            // Bei Sprachwechsel alle Bildschirme neu aufbauen.
            .id(language)
        }
        .tint(Theme.ember)
        .environment(coordinator)
        .environment(\.locale, AppLanguage.locale)
        .preferredColorScheme((AppAppearance(rawValue: appearance) ?? .system).colorScheme)
        // Startbildschirm beim allerersten Öffnen. Wer schon Trainings hat (z. B. nach einem Update),
        // bekommt ihn nicht, sondern wird still als „eingeführt“ markiert.
        .task {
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
        .fullScreenCover(isPresented: $showOnboarding) {
            OnboardingView {
                showOnboarding = false
            }
            .environment(\.locale, AppLanguage.locale)
            .preferredColorScheme((AppAppearance(rawValue: appearance) ?? .system).colorScheme)
        }
        .sheet(isPresented: $coordinator.showSettings) {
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
            WorkoutFlowView(workout: workout, resumeItem: coordinator.resumeItem)
                .environment(coordinator)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
    }
}

/// Die Tabs in ihrer Reihenfolge von links nach rechts (für die Richtung des Übergangs).
enum AppTab: Int, Hashable {
    case today, stats, history, awards, community
}

/// Übergang beim Tab-Wechsel (überarbeitet am 27.10.2026, Joshi fand den alten nicht flüssig):
/// Der neue Tab gleitet aus der Richtung herein, in der er in der Tab-Leiste liegt (rechts → von rechts),
/// und blendet dabei ein. Federnde Animation statt fester Dauer, wirkt weicher.
/// Mit „Bewegung reduzieren“ nur Einblenden.
// Grenze: TabView tauscht den alten Tab sofort aus, er kann nicht mit hinausgleiten.
// Das ginge nur mit eigener Tab-Leiste, dann fiele die native (Liquid Glass ab iOS 26) weg.
private struct TabEntrance: ViewModifier {
    /// +1 = von rechts, −1 = von links.
    var direction: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    @State private var enterFrom: CGFloat = 1

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(x: shown || reduceMotion ? 0 : 36 * enterFrom)
            .onAppear {
                enterFrom = direction
                withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.34, dampingFraction: 0.88)) {
                    shown = true
                }
            }
            .onDisappear {
                shown = false
            }
    }
}
