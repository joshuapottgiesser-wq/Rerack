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

    var body: some View {
        @Bindable var coordinator = coordinator

        ZStack {
            TabView {
                DashboardView()
                    .modifier(TabEntrance())
                    .tabItem { Label(L("Heute", "Today"), systemImage: "house.fill") }
                StatsView()
                    .modifier(TabEntrance())
                    .tabItem { Label(L("Statistik", "Stats"), systemImage: "chart.bar.fill") }
                HistoryView()
                    .modifier(TabEntrance())
                    .tabItem { Label(L("Verlauf", "History"), systemImage: "clock.fill") }
                AchievementsView()
                    .modifier(TabEntrance())
                    .tabItem { Label(L("Erfolge", "Awards"), systemImage: "star.fill") }
                if FeatureFlags.communityTeaser {
                    CommunityTeaserView()
                        .modifier(TabEntrance())
                        .tabItem { Label("Community", systemImage: "person.2.fill") }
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

/// Weicher Einstieg beim Tab-Wechsel statt hartem Schnitt: kurz einblenden und leicht nach oben gleiten.
/// Mit „Bewegung reduzieren“ nur einblenden. Kurz gehalten (0,22 s), damit es nicht bremst.
private struct TabEntrance: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 8)
            .onAppear {
                withAnimation(.easeOut(duration: reduceMotion ? 0.15 : 0.22)) {
                    shown = true
                }
            }
            .onDisappear {
                shown = false
            }
    }
}
