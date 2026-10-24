import SwiftUI
import SwiftData

/// Verlauf aller abgeschlossenen Trainings.
struct HistoryView: View {
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<Workout> { $0.finishedAt != nil }, sort: \Workout.startedAt, order: .reverse)
    private var workouts: [Workout]

    var body: some View {
        NavigationStack {
            ZStack {
                GlowBackground()
                if workouts.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "clock")
                            .font(.system(size: 30, weight: .bold))
                            .foregroundStyle(Theme.muted)
                        Text("Noch keine Trainings")
                            .font(.system(size: 18, weight: .heavy))
                            .foregroundStyle(Theme.fg)
                        Text("Abgeschlossene Trainings erscheinen hier.")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Theme.muted)
                    }
                } else {
                    List {
                        ForEach(workouts) { workout in
                            row(workout)
                                .listRowBackground(Color.clear)
                                .listRowSeparator(.hidden)
                                .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                        }
                        .onDelete(perform: delete)
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
            .navigationTitle("Verlauf")
        }
    }

    private func row(_ workout: Workout) -> some View {
        let minutes = Int(((workout.finishedAt ?? workout.startedAt).timeIntervalSince(workout.startedAt)) / 60)
        let records = workout.items.flatMap(\.sets).filter(\.isRecord).count
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(workout.title)
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundStyle(Theme.fg)
                Spacer()
                Text(workout.startedAt.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))
                    .font(AppFont.label)
                    .foregroundStyle(Theme.muted)
            }
            HStack(spacing: 14) {
                Label("\(minutes) min", systemImage: "timer")
                Label(Fmt.tons(workout.volume), systemImage: "scalemass")
                Label("\(workout.doneSetCount) Sätze", systemImage: "checkmark.circle")
                if records > 0 {
                    Label("\(records)", systemImage: "trophy.fill")
                        .foregroundStyle(Theme.goldInk)
                }
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Theme.muted)
            Text(workout.orderedItems.map(\.name).joined(separator: " · "))
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.muted)
                .lineLimit(2)
        }
        .glassCard(radius: 20, padding: 14)
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            context.delete(workouts[index])
        }
        try? context.save()
    }
}
