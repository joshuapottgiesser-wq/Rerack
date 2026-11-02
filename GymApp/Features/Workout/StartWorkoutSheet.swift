//
//  StartWorkoutSheet.swift
//
//  Fenster „Training starten“: frei, aus einer Vorlage oder das letzte Training wiederholen.
//  Legt das Training an, speichert es und übergibt es an den `WorkoutCoordinator`.
//

import SwiftUI
import SwiftData

/// „Training starten“: frei, aus einer Vorlage oder das letzte Training wiederholen.
struct StartWorkoutSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(WorkoutCoordinator.self) private var coordinator

    @Query(sort: \WorkoutTemplate.sortIndex) private var templates: [WorkoutTemplate]
    @Query(filter: #Predicate<Workout> { $0.finishedAt != nil }, sort: \Workout.startedAt, order: .reverse)
    private var history: [Workout]
    @Query private var library: [Exercise]

    var body: some View {
        NavigationStack {
            ZStack {
                GlowBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Button {
                            start(title: "Freies Training", names: [])
                        } label: {
                            HStack(spacing: 14) {
                                Image(systemName: "plus")
                                    .font(.system(size: 22, weight: .heavy))
                                    .frame(width: 48, height: 48)
                                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.onAccent.opacity(0.16)))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(L("Freies Training", "Free workout"))
                                        .font(.system(size: 19, weight: .heavy))
                                    Text(L("Leer starten, Übungen selbst wählen", "Start empty, pick exercises yourself"))
                                        .font(.system(size: 14, weight: .semibold))
                                }
                                Spacer()
                            }
                            .padding(16)
                        }
                        .buttonStyle(ChunkyButtonStyle(height: 80))

                        SectionTitle(title: L("Deine Vorlagen", "Your templates"))
                            .padding(.top, 4)

                        ForEach(templates) { template in
                            Button {
                                start(title: template.name, names: template.exerciseNames)
                            } label: {
                                templateRow(template)
                            }
                            .buttonStyle(.plain)
                        }

                        if let last = history.first {
                            Button {
                                start(title: last.title, names: last.orderedItems.map(\.name))
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "arrow.counterclockwise")
                                        .font(.system(size: 20, weight: .bold))
                                        .foregroundStyle(Theme.data)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(L("Letztes Training wiederholen", "Repeat last workout"))
                                            .font(.system(size: 15, weight: .heavy))
                                            .foregroundStyle(Theme.fg)
                                        Text(Names.show(last.title) + " · " + Fmt.weekday(last.startedAt))
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(Theme.muted)
                                    }
                                    Spacer()
                                }
                                .glassCard(radius: 22, padding: 14)
                            }
                            .buttonStyle(.plain)
                            .padding(.top, 8)
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle(L("Training starten", "Start workout"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Abbrechen", "Cancel")) { dismiss() }
                }
            }
        }
    }

    private func templateRow(_ template: WorkoutTemplate) -> some View {
        var seen = Set<String>()
        let muscles = template.exerciseNames
            .map { SeedData.muscle(for: $0) }
            .filter { seen.insert($0).inserted }
        return HStack(spacing: 12) {
            Text(String(Names.show(template.name).prefix(1)))
                .font(AppFont.number(22))
                .foregroundStyle(Theme.fg)
                .frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.emberSoft))
            VStack(alignment: .leading, spacing: 2) {
                Text(Names.show(template.name))
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundStyle(Theme.fg)
                Text(L("\(template.exerciseNames.count) Übungen", "\(template.exerciseNames.count) exercises") + " · " + muscles.map { Names.show($0) }.joined(separator: ", "))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Theme.muted)
        }
        .glassCard(radius: 22, padding: 14)
    }

    private func start(title: String, names: [String]) {
        let workout = Workout(title: title)
        context.insert(workout)
        for (index, name) in names.enumerated() {
            let muscle = library.first { $0.name == name }?.muscle ?? SeedData.muscle(for: name)
            let item = WorkoutBuilder.makeItem(order: index, name: name, muscle: muscle, history: history)
            workout.items.append(item)
        }
        try? context.save()
        // Schließt das Fenster selbst (ohne Animation) und öffnet danach sofort das Training.
        coordinator.begin(workout)
    }
}
