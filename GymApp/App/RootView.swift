import SwiftUI
import SwiftData
import Observation

/// Steuert, welcher Workout-Ablauf und welche Sheets gerade offen sind.
@Observable
final class WorkoutCoordinator {
    var showStart = false
    var showSettings = false
    var activeWorkout: Workout?

    func begin(_ workout: Workout) {
        showStart = false
        // Kurz warten, bis das Start-Sheet geschlossen ist, dann den Workout-Bildschirm öffnen.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            self.activeWorkout = workout
        }
    }

    func close() {
        activeWorkout = nil
    }
}

struct RootView: View {
    @State private var coordinator = WorkoutCoordinator()
    @AppStorage(AppLanguage.storageKey) private var language = AppLanguage.system.rawValue
    @AppStorage(AppAppearance.storageKey) private var appearance = AppAppearance.system.rawValue

    var body: some View {
        @Bindable var coordinator = coordinator

        ZStack {
            TabView {
                DashboardView()
                    .tabItem { Label(L("Heute", "Today"), systemImage: "house.fill") }
                StatsView()
                    .tabItem { Label(L("Statistik", "Stats"), systemImage: "chart.bar.fill") }
                HistoryView()
                    .tabItem { Label(L("Verlauf", "History"), systemImage: "clock.fill") }
                AchievementsView()
                    .tabItem { Label(L("Erfolge", "Awards"), systemImage: "star.fill") }
            }
            // Bei Sprachwechsel alle Bildschirme neu aufbauen.
            .id(language)
        }
        .tint(Theme.ember)
        .environment(coordinator)
        .environment(\.locale, AppLanguage.locale)
        .preferredColorScheme((AppAppearance(rawValue: appearance) ?? .system).colorScheme)
        .sheet(isPresented: $coordinator.showSettings) {
            SettingsView()
                .environment(coordinator)
        }
        .sheet(isPresented: $coordinator.showStart) {
            StartWorkoutSheet()
                .environment(coordinator)
        }
        .fullScreenCover(item: $coordinator.activeWorkout) { workout in
            WorkoutFlowView(workout: workout)
                .environment(coordinator)
        }
    }
}
