import SwiftUI
import SwiftData
import Observation

/// Steuert, welcher Workout-Ablauf gerade offen ist.
@Observable
final class WorkoutCoordinator {
    var showStart = false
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

    var body: some View {
        @Bindable var coordinator = coordinator

        TabView {
            DashboardView()
                .tabItem { Label("Heute", systemImage: "house.fill") }
            StatsView()
                .tabItem { Label("Statistik", systemImage: "chart.bar.fill") }
            HistoryView()
                .tabItem { Label("Verlauf", systemImage: "clock.fill") }
            AchievementsView()
                .tabItem { Label("Erfolge", systemImage: "star.fill") }
        }
        .tint(Theme.ember)
        .environment(coordinator)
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
