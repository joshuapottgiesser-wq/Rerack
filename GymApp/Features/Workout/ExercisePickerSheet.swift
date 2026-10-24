import SwiftUI
import SwiftData

/// Übungsbibliothek mit Suche und Muskelgruppen-Filter.
struct ExercisePickerSheet: View {
    @Bindable var workout: Workout
    let history: [Workout]
    /// Beim Bearbeiten vergangener Trainings werden neue Sätze direkt als erledigt angelegt.
    var newSetsDone: Bool = false

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Exercise.name) private var library: [Exercise]

    @State private var query = ""
    @State private var muscle = "Alle"

    private var filtered: [Exercise] {
        let text = query.trimmingCharacters(in: .whitespaces)
        return library.filter { exercise in
            (muscle == "Alle" || exercise.muscle == muscle)
                && (text.isEmpty
                    || exercise.name.localizedCaseInsensitiveContains(text)
                    || Names.show(exercise.name).localizedCaseInsensitiveContains(text))
        }
        .sorted { Names.show($0.name) < Names.show($1.name) }
    }

    var body: some View {
        let trimmed = query.trimmingCharacters(in: .whitespaces)

        NavigationStack {
            VStack(spacing: 0) {
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(["Alle"] + SeedData.muscles, id: \.self) { name in
                            FilterChip(title: Names.show(name), selected: muscle == name) {
                                muscle = name
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                }
                .scrollIndicators(.hidden)

                List {
                    ForEach(filtered) { exercise in
                        let added = workout.items.contains { $0.name == exercise.name }
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(Names.show(exercise.name))
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(Theme.fg)
                                Text(Names.show(exercise.muscle) + " · " + Names.show(exercise.equipment))
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(Theme.muted)
                            }
                            Spacer()
                            Button {
                                toggle(exercise)
                            } label: {
                                Image(systemName: added ? "checkmark" : "plus")
                                    .font(.system(size: 15, weight: .heavy))
                                    .foregroundStyle(added ? Color.white : Theme.fg)
                                    .frame(width: 40, height: 40)
                                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(added ? Theme.ember : Theme.track))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(added
                                ? L("\(Names.show(exercise.name)) ist im Training", "\(Names.show(exercise.name)) is in the workout")
                                : L("\(Names.show(exercise.name)) hinzufügen", "Add \(Names.show(exercise.name))"))
                        }
                        .padding(.vertical, 4)
                        .listRowBackground(Color.clear)
                    }

                    if filtered.isEmpty {
                        Text(L("Keine Übung gefunden. Leg sie einfach als eigene Übung an.", "No exercise found. Just add it as a custom exercise."))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                            .listRowBackground(Color.clear)
                    }

                    Button {
                        addCustom(name: trimmed)
                    } label: {
                        Label(trimmed.isEmpty
                              ? L("Eigene Übung anlegen", "Create custom exercise")
                              : L("„\(trimmed)“ als eigene Übung anlegen", "Create “\(trimmed)” as custom exercise"),
                              systemImage: "plus.circle")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(Theme.ember)
                    }
                    .disabled(trimmed.isEmpty)
                    .listRowBackground(Color.clear)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
            .background(Theme.bg)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: L("Übung suchen", "Search exercise"))
            .navigationTitle(L("Übung hinzufügen", "Add exercise"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Fertig", "Done")) { dismiss() }
                        .fontWeight(.heavy)
                }
            }
        }
        .presentationDetents([.large])
    }

    private func toggle(_ exercise: Exercise) {
        if let existing = workout.items.first(where: { $0.name == exercise.name }) {
            guard !existing.isStarted || newSetsDone else { return }
            workout.items.removeAll { $0 === existing }
            context.delete(existing)
            workout.renumber(workout.orderedItems)
        } else {
            append(name: exercise.name, muscle: exercise.muscle)
        }
        Haptics.tap()
    }

    private func addCustom(name: String) {
        guard !name.isEmpty else { return }
        let muscleName = muscle == "Alle" ? "Sonstiges" : muscle
        let exists = library.contains { $0.name.caseInsensitiveCompare(name) == .orderedSame }
        if !exists {
            context.insert(Exercise(name: name, muscle: muscleName, equipment: "Eigene Übung", isCustom: true))
        }
        if !workout.items.contains(where: { $0.name == name }) {
            append(name: name, muscle: muscleName)
        }
        query = ""
        Haptics.success()
    }

    private func append(name: String, muscle: String) {
        let item = WorkoutBuilder.makeItem(order: workout.items.count, name: name, muscle: muscle, history: history.filter { $0 !== workout })
        if newSetsDone {
            for set in item.sets {
                set.done = true
                set.completedAt = workout.startedAt
            }
        }
        workout.items.append(item)
    }
}
