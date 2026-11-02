//
//  WorkoutDetailView.swift
//
//  Ansicht eines vergangenen Trainings (nur lesen). „Bearbeiten“ öffnet `WorkoutEditView`
//  als eigenes Fenster. Gelöscht wird erst, wenn dieses Fenster zu ist (siehe `handleEditDismiss`).
//

import SwiftUI
import SwiftData

/// Ansicht eines vergangenen Trainings (nur lesen). Bearbeiten öffnet sich separat als Fenster.
struct WorkoutDetailView: View {
    @Bindable var workout: Workout

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(filter: #Predicate<Workout> { $0.finishedAt != nil }, sort: \Workout.startedAt)
    private var finished: [Workout]

    @State private var editing = false
    @State private var pendingDelete = false

    var body: some View {
        let items = workout.orderedItems
        let minutes = Int(((workout.finishedAt ?? workout.startedAt).timeIntervalSince(workout.startedAt)) / 60)
        let records = workout.items.flatMap(\.sets).filter(\.isRecord).count

        ZStack {
            GlowBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Fmt.longDay(workout.startedAt) + " · " + Fmt.time(workout.startedAt))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                        Text(Names.show(workout.title))
                            .font(AppFont.title(30))
                            .foregroundStyle(Theme.fg)
                    }

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        statTile(title: L("Dauer", "Duration"), value: "\(minutes) min", symbol: "timer")
                        statTile(title: L("Volumen", "Volume"), value: Fmt.tons(workout.volume), symbol: "scalemass")
                        statTile(title: L("Sätze", "Sets"), value: "\(workout.doneSetCount)", symbol: "checkmark.circle")
                        statTile(title: L("Rekorde", "Records"), value: "\(records)", symbol: "trophy.fill", highlight: records > 0)
                    }

                    TogetherHistoryCard(workoutStart: workout.startedAt)

                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        exerciseCard(item, number: index + 1)
                    }

                    if items.isEmpty {
                        Text(L("Dieses Training enthält keine Übungen.", "This workout has no exercises."))
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Theme.muted)
                            .frame(maxWidth: .infinity)
                            .glassCard(padding: 20)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle(L("Training", "Workout"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(L("Bearbeiten", "Edit")) {
                    editing = true
                }
                .fontWeight(.bold)
            }
        }
        .sheet(isPresented: $editing, onDismiss: handleEditDismiss) {
            NavigationStack {
                WorkoutEditView(workout: workout) {
                    pendingDelete = true
                }
            }
        }
    }

    // MARK: Bausteine

    private func statTile(title: String, value: String, symbol: String, highlight: Bool = false) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(highlight ? Color(red: 0.16, green: 0.10, blue: 0) : Theme.muted)
                .frame(width: 36, height: 36)
                .background(Circle().fill(highlight ? Theme.gold : Theme.track))
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(AppFont.label)
                    .foregroundStyle(Theme.muted)
                Text(value)
                    .font(AppFont.number(24))
                    .foregroundStyle(Theme.fg)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
        }
        .glassCard(radius: 20, padding: 12)
        .accessibilityElement(children: .combine)
    }

    private func exerciseCard(_ item: WorkoutExercise, number: Int) -> some View {
        let sets = item.orderedSets
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(Names.show(item.name))
                        .font(.system(size: 17, weight: .heavy))
                        .foregroundStyle(Theme.fg)
                    Text(Names.show(item.muscle))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                }
                Spacer()
                Text(Fmt.int(Int(item.volume)) + " kg")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.muted)
                    .monospacedDigit()
            }

            ForEach(Array(sets.enumerated()), id: \.element.id) { index, set in
                HStack(spacing: 10) {
                    Text("\(index + 1)")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundStyle(set.isRecord ? Color(red: 0.16, green: 0.10, blue: 0) : Theme.muted)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(set.isRecord ? Theme.gold : Theme.track))
                    Text(set.side.text)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Theme.fg)
                        .monospacedDigit()
                    if set.isRecord {
                        Text(L("Rekord", "Record"))
                            .font(.system(size: 11, weight: .heavy))
                            .foregroundStyle(Theme.goldInk)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Theme.goldSoft))
                    }
                    Spacer()
                    if set.weight > 0 {
                        Text("e1RM " + Fmt.kg(set.e1RM))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                            .monospacedDigit()
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .glassCard(padding: 14)
    }

    // MARK: Löschen nach dem Schließen des Bearbeiten-Fensters

    private func handleEditDismiss() {
        guard pendingDelete else { return }
        pendingDelete = false
        let target = workout
        let remaining = finished.filter { $0 !== target }
        let modelContext = context
        dismiss()
        // Erst löschen, wenn diese Ansicht verschwunden ist, damit nichts mehr auf das Training zugreift.
        // Würde sofort gelöscht, könnte die noch sichtbare Ansicht auf ein gelöschtes Objekt zugreifen und abstürzen.
        // 0,45 s reichen für die Schließen-Animation.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            modelContext.delete(target)
            try? modelContext.save()
            RecordRecalculator.recompute(remaining)
            try? modelContext.save()
        }
    }
}
