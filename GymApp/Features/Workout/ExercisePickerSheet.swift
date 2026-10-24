import SwiftUI
import SwiftData

/// Übungsbibliothek mit Suche und Muskelgruppen-Filter.
struct ExercisePickerSheet: View {
    @Bindable var workout: Workout
    let history: [Workout]

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Exercise.name) private var library: [Exercise]

    @State private var query = ""
    @State private var muscle = "Alle"

    private var filtered: [Exercise] {
        let text = query.trimmingCharacters(in: .whitespaces)
        return library.filter { exercise in
            (muscle == "Alle" || exercise.muscle == muscle)
                && (text.isEmpty || exercise.name.localizedCaseInsensitiveContains(text))
        }
    }

    var body: some View {
        let trimmed = query.trimmingCharacters(in: .whitespaces)

        NavigationStack {
            VStack(spacing: 0) {
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(["Alle"] + SeedData.muscles, id: \.self) { name in
                            FilterChip(title: name, selected: muscle == name) {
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
                                Text(exercise.name)
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(Theme.fg)
                                Text("\(exercise.muscle) · \(exercise.equipment)")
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
                            .accessibilityLabel(added ? "\(exercise.name) ist im Training" : "\(exercise.name) hinzufügen")
                        }
                        .padding(.vertical, 4)
                        .listRowBackground(Color.clear)
                    }

                    if filtered.isEmpty {
                        Text("Keine Übung gefunden. Leg sie einfach als eigene Übung an.")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                            .listRowBackground(Color.clear)
                    }

                    Button {
                        addCustom(name: trimmed)
                    } label: {
                        Label(trimmed.isEmpty ? "Eigene Übung anlegen" : "„\(trimmed)“ als eigene Übung anlegen", systemImage: "plus.circle")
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
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Übung suchen")
            .navigationTitle("Übung hinzufügen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                        .fontWeight(.heavy)
                }
            }
        }
        .presentationDetents([.large])
    }

    private func toggle(_ exercise: Exercise) {
        if let existing = workout.items.first(where: { $0.name == exercise.name }) {
            guard !existing.isStarted else { return }
            workout.items.removeAll { $0 === existing }
            context.delete(existing)
            workout.renumber(workout.orderedItems)
        } else {
            let item = WorkoutBuilder.makeItem(order: workout.items.count, name: exercise.name, muscle: exercise.muscle, history: history)
            workout.items.append(item)
        }
        Haptics.tap()
    }

    private func addCustom(name: String) {
        guard !name.isEmpty else { return }
        let exists = library.contains { $0.name.caseInsensitiveCompare(name) == .orderedSame }
        if !exists {
            context.insert(Exercise(name: name, muscle: muscle == "Alle" ? "Sonstiges" : muscle, equipment: "Eigene Übung", isCustom: true))
        }
        if !workout.items.contains(where: { $0.name == name }) {
            let item = WorkoutBuilder.makeItem(order: workout.items.count, name: name, muscle: muscle == "Alle" ? "Sonstiges" : muscle, history: history)
            workout.items.append(item)
        }
        query = ""
        Haptics.success()
    }
}
