//
//  HistoryView.swift
//
//  Tab „Verlauf“: alle abgeschlossenen Trainings, neueste zuerst. Tippen öffnet die Ansicht,
//  Wischen löscht. Nach dem Löschen werden die Rekord-Markierungen neu berechnet.
//

import SwiftUI
import SwiftData

/// Verlauf aller abgeschlossenen Trainings. Tippen öffnet die Ansicht, von dort aus lässt sich bearbeiten.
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
                        Text(L("Noch keine Trainings", "No workouts yet"))
                            .font(.system(size: 18, weight: .heavy))
                            .foregroundStyle(Theme.fg)
                        Text(L("Abgeschlossene Trainings erscheinen hier.", "Finished workouts show up here."))
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Theme.muted)
                    }
                    .tabContentEntrance()
                } else {
                    List {
                        Text(L("Tippe auf ein Training, um es anzusehen. Wische nach links zum Löschen.",
                               "Tap a workout to view it. Swipe left to delete."))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)

                        ForEach(workouts) { workout in
                            NavigationLink(value: workout) {
                                row(workout)
                            }
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                            .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                        }
                        .onDelete(perform: delete)
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .tabContentEntrance()
                }
            }
            .navigationTitle(L("Verlauf", "History"))
            .navigationDestination(for: Workout.self) { workout in
                WorkoutDetailView(workout: workout)
            }
        }
    }

    private func row(_ workout: Workout) -> some View {
        let minutes = Int(((workout.finishedAt ?? workout.startedAt).timeIntervalSince(workout.startedAt)) / 60)
        let records = workout.items.flatMap(\.sets).filter(\.isRecord).count
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(Names.show(workout.title))
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundStyle(Theme.fg)
                Spacer()
                Text(Fmt.shortDay(workout.startedAt))
                    .font(AppFont.label)
                    .foregroundStyle(Theme.muted)
            }
            HStack(spacing: 14) {
                Label("\(minutes) min", systemImage: "timer")
                Label(Fmt.tons(workout.volume), systemImage: "scalemass")
                Label(L("\(workout.doneSetCount) Sätze", "\(workout.doneSetCount) sets"), systemImage: "checkmark.circle")
                if records > 0 {
                    Label("\(records)", systemImage: "trophy.fill")
                        .foregroundStyle(Theme.goldInk)
                }
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Theme.muted)
            Text(workout.orderedItems.map { Names.show($0.name) }.joined(separator: " · "))
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.muted)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 20, padding: 14)
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            context.delete(workouts[index])
        }
        try? context.save()
        RecordRecalculator.recompute(workouts.filter { !$0.isDeleted })
        try? context.save()
    }
}
