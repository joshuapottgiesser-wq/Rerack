import SwiftUI
import SwiftData

@main
struct GymAppApp: App {
    let container: ModelContainer = {
        let schema = Schema([
            Exercise.self,
            WorkoutTemplate.self,
            Workout.self,
            WorkoutExercise.self,
            SetEntry.self
        ])
        do {
            return try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema))
        } catch {
            fatalError("Datenbank konnte nicht geladen werden: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
                .onAppear {
                    SeedData.seedIfNeeded(container.mainContext)
                }
        }
        .modelContainer(container)
    }
}
