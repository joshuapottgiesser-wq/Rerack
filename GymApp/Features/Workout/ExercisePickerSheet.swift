//
//  ExercisePickerSheet.swift
//
//  Übungsbibliothek mit Suche und Muskel-Filter. Tippen fügt eine Übung zum Training hinzu und schließt
//  das Fenster sofort (Joshi, 08.11.2026: vorher musste man zusätzlich den Haken antippen). Eine schon
//  gewählte Übung nimmt Tippen wieder heraus, solange noch kein Satz erledigt ist; das Fenster bleibt dann offen.
//

import SwiftUI
import SwiftData

/// Auswahl für ein Training. Die Liste selbst ist `ExerciseLibraryPicker`, die auch der Vorlagen-Editor nutzt.
struct ExercisePickerSheet: View {
    @Bindable var workout: Workout
    let history: [Workout]
    /// Beim Bearbeiten vergangener Trainings werden neue Sätze direkt als erledigt angelegt.
    var newSetsDone: Bool = false

    @Environment(\.modelContext) private var context
    /// Train Together: Neue Übungen nur ins eigene Training, nicht in den gemeinsamen Plan (Joshi, 02.11.2026).
    @State private var onlyForMe = false

    /// Beim Bearbeiten alter Trainings nie: Die haben nichts mit einer laufenden Sitzung zu tun.
    private var offersOnlyForMe: Bool {
        !newSetsDone && TogetherService.shared.isInSession
    }

    var body: some View {
        ExerciseLibraryPicker(
            // Namen der Übungen, die schon im Training sind, einmal statt pro Zeile.
            addedNames: Set(workout.items.map(\.name)),
            history: history,
            addedLabel: { L("\($0) ist im Training", "\($0) is in the workout") },
            onToggle: { toggle($0) },
            onCreate: { exercise in
                if !workout.items.contains(where: { $0.name == exercise.name }) {
                    append(name: exercise.name, muscle: exercise.muscle)
                }
            },
            onlyForMe: offersOnlyForMe ? $onlyForMe : nil,
            closesAfterAdd: true
        )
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

    private func append(name: String, muscle: String) {
        if onlyForMe && offersOnlyForMe {
            TogetherService.shared.markLocalOnly(name)
        }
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

/// Übungsbibliothek mit Suche und Muskelgruppen-Filter. Was Antippen bewirkt, entscheidet der Aufrufer.
struct ExerciseLibraryPicker: View {
    let addedNames: Set<String>
    /// Für das geschätzte Maximum in der Liste.
    let history: [Workout]
    /// Vorlesetext einer schon gewählten Übung, bekommt den angezeigten Namen.
    let addedLabel: (String) -> String
    let onToggle: (Exercise) -> Void
    /// Eine eigene Übung wurde angelegt.
    let onCreate: (Exercise) -> Void
    /// Train Together: Auswahl „Für alle / Nur für mich“ oben. `nil` = nicht anzeigen.
    var onlyForMe: Binding<Bool>? = nil
    /// Training: Hinzufügen schließt das Fenster sofort, statt Haken gibt es nur „Schließen“.
    /// Vorlagen-Editor: aus, dort wählt man mehrere Übungen nacheinander.
    var closesAfterAdd = false

    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Exercise.name) private var library: [Exercise]
    @AppStorage("weeklyGoal") private var weeklyGoal = 3

    @State private var query = ""
    @State private var muscle = "Alle"
    @State private var showCustom = false
    @State private var customPrefill = ""
    /// Eigene Übung angelegt: Nach dem Schließen des Anlege-Fensters auch die Auswahl schließen.
    @State private var closeAfterCustom = false

    /// Gefilterte und sortierte Übungen. Wird einmal pro Durchlauf berechnet (29.10.2026). Vorher lief die
    /// Rechnung bei jedem Buchstaben zweimal, und beim Sortieren wurde jeder Name pro Vergleich neu übersetzt.
    private func filtered(_ text: String) -> [Exercise] {
        library
            .filter { exercise in
                muscle == "Alle" || exercise.muscle == muscle
            }
            .map { (exercise: $0, shown: Names.show($0.name)) }
            .filter { entry in
                text.isEmpty
                    || entry.exercise.name.localizedCaseInsensitiveContains(text)
                    || entry.shown.localizedCaseInsensitiveContains(text)
            }
            .sorted { $0.shown < $1.shown }
            .map { $0.exercise }
    }

    var body: some View {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        let rows = filtered(trimmed)
        // Geschätztes Maximum pro Übung (Joshi, 02.11.2026: in der Auswahl immer sichtbar). Die Engine kommt aus
        // dem Zwischenspeicher, das Verzeichnis wird einmal gebaut.
        let engine = ProgressCache.shared.engine(workouts: history, weeklyGoal: weeklyGoal)

        NavigationStack {
            VStack(spacing: 0) {
                if let onlyForMe {
                    Picker(L("Hinzufügen für", "Add for"), selection: onlyForMe) {
                        Text(L("Für alle", "For everyone")).tag(false)
                        Text(L("Nur für mich", "Just for me")).tag(true)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                }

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
                    ForEach(rows) { exercise in
                        let added = addedNames.contains(exercise.name)
                        let best = ProgressCache.shared.estimatedMax(for: exercise.name, engine: engine)
                        // Die ganze Zeile ist tippbar, nicht nur das Plus.
                        Button {
                            onToggle(exercise)
                            if closesAfterAdd && !added {
                                dismiss()
                            }
                        } label: {
                            HStack(spacing: 12) {
                                ExerciseFigureTile(name: exercise.name, size: 44)
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(Names.show(exercise.name))
                                            .font(.system(size: 16, weight: .bold))
                                            .foregroundStyle(Theme.fg)
                                        if exercise.isCustom {
                                            Text(L("Eigene", "Custom"))
                                                .font(.system(size: 10, weight: .heavy))
                                                .foregroundStyle(Theme.ember)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(Capsule().fill(Theme.emberSoft))
                                        }
                                    }
                                    Text(Names.show(exercise.muscle) + " · " + Names.show(exercise.equipment))
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(Theme.muted)
                                }
                                Spacer()
                                if let best {
                                    VStack(alignment: .trailing, spacing: 0) {
                                        Text("\(Fmt.kg(best.value.rounded())) kg")
                                            .font(AppFont.number(19))
                                            .foregroundStyle(best.recent ? Theme.fg : Theme.muted)
                                            .monospacedDigit()
                                        Text(best.recent ? L("1RM ca.", "Est. 1RM") : L("1RM, älter", "1RM, older"))
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(Theme.muted)
                                    }
                                }
                                Image(systemName: added ? "checkmark" : "plus")
                                    .font(.system(size: 15, weight: .heavy))
                                    .foregroundStyle(added ? Theme.onAccent : Theme.fg)
                                    .frame(width: 40, height: 40)
                                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(added ? Theme.ember : Theme.track))
                            }
                            .padding(.vertical, 4)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(added
                            ? addedLabel(Names.show(exercise.name))
                            : L("\(Names.show(exercise.name)) hinzufügen", "Add \(Names.show(exercise.name))"))
                        .accessibilityValue(best.map { L("1RM ca. \(Fmt.kg($0.value.rounded())) Kilogramm", "Estimated 1RM \(Fmt.kg($0.value.rounded())) kilograms") } ?? "")
                        .listRowBackground(Color.clear)
                    }

                    if rows.isEmpty {
                        Text(L("Keine Übung gefunden. Leg sie einfach als eigene Übung an.", "No exercise found. Just add it as a custom exercise."))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                            .listRowBackground(Color.clear)
                    }

                    Button {
                        customPrefill = trimmed
                        showCustom = true
                    } label: {
                        Label(trimmed.isEmpty
                              ? L("Eigene Übung anlegen", "Create custom exercise")
                              : L("„\(trimmed)“ als eigene Übung anlegen", "Create “\(trimmed)” as custom exercise"),
                              systemImage: "plus.circle")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(Theme.ember)
                    }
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
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        customPrefill = ""
                        showCustom = true
                    } label: {
                        Image(systemName: "plus")
                            .fontWeight(.bold)
                    }
                    .accessibilityLabel(L("Eigene Übung anlegen", "Create custom exercise"))
                }
                if closesAfterAdd {
                    // Hinzufügen schließt schon selbst, hier nur ohne Auswahl wieder raus.
                    ToolbarItem(placement: .cancellationAction) {
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .fontWeight(.bold)
                        }
                        .tint(Theme.fg)
                        .accessibilityLabel(L("Schließen", "Close"))
                    }
                } else {
                    // Haken statt Text: bestätigt die Auswahl, die gewählten Übungen sind dann im Training (Joshi, 26.10.2026).
                    ToolbarItem(placement: .confirmationAction) {
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "checkmark")
                                .fontWeight(.heavy)
                        }
                        .tint(Theme.ember)
                        .accessibilityLabel(L("Fertig, Übungen übernehmen", "Done, add exercises"))
                    }
                }
            }
        }
        .presentationDetents([.large])
        .sheet(isPresented: $showCustom, onDismiss: {
            // Erst schließen, wenn das Anlege-Fenster weg ist. Zwei Fenster gleichzeitig schließen klappt nicht sauber.
            if closeAfterCustom {
                closeAfterCustom = false
                dismiss()
            }
        }) {
            CustomExerciseSheet(initialName: customPrefill) { exercise in
                query = ""
                muscle = "Alle"
                onCreate(exercise)
                closeAfterCustom = closesAfterAdd
            }
        }
    }
}
