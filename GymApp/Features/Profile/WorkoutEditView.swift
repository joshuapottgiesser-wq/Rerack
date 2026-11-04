//
//  WorkoutEditView.swift
//
//  Bearbeiten eines vergangenen Trainings: Name, Übungen, Sätze. Beim Schließen werden leere
//  Übungen entfernt, Rekorde neu berechnet und der Zwischenspeicher der Statistik verworfen.
//

import SwiftUI
import SwiftData
import UIKit

/// Bearbeiten eines vergangenen Trainings: Name, Übungen und Sätze. Beginn und Dauer bleiben fest.
struct WorkoutEditView: View {
    @Bindable var workout: Workout
    /// Wird aufgerufen, wenn das Training gelöscht werden soll. Das Löschen selbst übernimmt die aufrufende Ansicht,
    /// nachdem sich dieses Fenster geschlossen hat.
    var onDelete: () -> Void = {}

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(filter: #Predicate<Workout> { $0.finishedAt != nil }, sort: \Workout.startedAt)
    private var finished: [Workout]

    @State private var showPicker = false
    /// Rückfrage zum Löschen klappt direkt am Knopf auf. Der System-Dialog erschien unter iOS 26
    /// oben am Bildschirm, obwohl er am Knopf hing (Joshi, 04.11.2026).
    @State private var confirmDelete = false
    @State private var isDeleting = false

    var body: some View {
        let items = workout.orderedItems

        ZStack {
            GlowBackground()
            ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    generalCard

                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        ExerciseEditCard(
                            item: item,
                            index: index,
                            total: items.count,
                            onMove: { offset in move(item, by: offset) },
                            onDelete: { remove(item) }
                        )
                    }

                    Button {
                        showPicker = true
                    } label: {
                        Label(L("Übung hinzufügen", "Add exercise"), systemImage: "plus")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(Theme.fg)
                            .frame(maxWidth: .infinity, minHeight: 56)
                            .overlay(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .strokeBorder(Theme.trackStrong, style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                            )
                    }
                    .buttonStyle(.plain)

                    deleteSection
                        .id(Self.deleteAnchor)
                        .padding(.top, 8)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .onChange(of: confirmDelete) { _, open in
                // Aufgeklappte Rückfrage ganz zeigen, auch wenn der Knopf am unteren Rand stand.
                guard open else { return }
                withAnimation(reduceMotion ? nil : .snappy) {
                    proxy.scrollTo(Self.deleteAnchor, anchor: .bottom)
                }
            }
            }
        }
        .navigationTitle(L("Training bearbeiten", "Edit workout"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(L("Fertig", "Done")) { dismiss() }
                    .fontWeight(.heavy)
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button(L("Fertig", "Done")) { hideKeyboard() }
                    .fontWeight(.heavy)
            }
        }
        .sheet(isPresented: $showPicker) {
            ExercisePickerSheet(workout: workout, history: finished, newSetsDone: true)
        }
        .onDisappear {
            finalize()
        }
    }

    // MARK: Löschen

    private static let deleteAnchor = "deleteWorkout"

    /// Knopf „Training löschen“. Antippen klappt an derselben Stelle die Rückfrage auf.
    @ViewBuilder
    private var deleteSection: some View {
        if confirmDelete {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L("Training löschen?", "Delete workout?"))
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundStyle(Theme.fg)
                    Text(L("Das Training und alle Sätze werden endgültig entfernt.", "The workout and all its sets will be removed permanently."))
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 10) {
                    Button {
                        withAnimation(reduceMotion ? nil : .snappy) { confirmDelete = false }
                    } label: {
                        Text(L("Abbrechen", "Cancel"))
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(Theme.fg)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.track))
                            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button(role: .destructive) {
                        deleteWorkout()
                    } label: {
                        Label(L("Löschen", "Delete"), systemImage: "trash")
                            .font(.system(size: 15, weight: .heavy))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.red))
                            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .glassCard(padding: 16)
            .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
        } else {
            Button(role: .destructive) {
                withAnimation(reduceMotion ? nil : .snappy) { confirmDelete = true }
            } label: {
                Label(L("Training löschen", "Delete workout"), systemImage: "trash")
                    .font(.system(size: 15, weight: .bold))
                    .frame(maxWidth: .infinity, minHeight: 48)
            }
            .transition(.opacity)
        }
    }

    // MARK: Allgemein

    private var generalCard: some View {
        let minutes = Int(((workout.finishedAt ?? workout.startedAt).timeIntervalSince(workout.startedAt)) / 60)

        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(L("Name", "Name"))
                    .font(AppFont.label)
                    .foregroundStyle(Theme.muted)
                TextField(L("Name des Trainings", "Workout name"), text: titleBinding)
                    .font(.system(size: 20, weight: .heavy))
                    .foregroundStyle(Theme.fg)
                    .submitLabel(.done)
            }

            Divider()

            HStack {
                Text(L("Beginn", "Start"))
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.fg)
                Spacer()
                Text(Fmt.shortDay(workout.startedAt) + " · " + Fmt.time(workout.startedAt))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }

            Divider()

            HStack {
                Text(L("Dauer", "Duration"))
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.fg)
                Spacer()
                Text("\(minutes) min")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                    .monospacedDigit()
            }

            Divider()

            HStack(spacing: 14) {
                Label(Fmt.tons(workout.volume), systemImage: "scalemass")
                Label(L("\(workout.doneSetCount) Sätze", "\(workout.doneSetCount) sets"), systemImage: "checkmark.circle")
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Theme.muted)
        }
        .glassCard(padding: 16)
    }

    private var titleBinding: Binding<String> {
        Binding(
            get: { Names.show(workout.title) },
            // Höchstens 40 Zeichen wie im laufenden Training. Angezeigte englische Standardnamen
            // werden wieder deutsch gespeichert (Q4).
            set: { workout.title = Names.stored(String($0.prefix(40))) }
        )
    }

    // MARK: Aktionen

    private func move(_ item: WorkoutExercise, by offset: Int) {
        var ordered = workout.orderedItems
        guard let from = ordered.firstIndex(where: { $0 === item }) else { return }
        let to = from + offset
        guard ordered.indices.contains(to) else { return }
        ordered.swapAt(from, to)
        withAnimation(.snappy) {
            workout.renumber(ordered)
        }
        Haptics.tap()
    }

    private func remove(_ item: WorkoutExercise) {
        withAnimation(.snappy) {
            workout.items.removeAll { $0 === item }
            context.delete(item)
            workout.renumber(workout.orderedItems)
        }
        Haptics.tap()
    }

    private func deleteWorkout() {
        isDeleting = true
        onDelete()
        dismiss()
    }

    /// Beim Verlassen: leere Übungen entfernen, Rekorde neu berechnen, speichern.
    private func finalize() {
        guard !isDeleting, !workout.isDeleted else { return }
        let empty = workout.items.filter { $0.sets.isEmpty }
        if !empty.isEmpty {
            workout.items.removeAll { $0.sets.isEmpty }
            empty.forEach { context.delete($0) }
            workout.renumber(workout.orderedItems)
        }
        if workout.title.trimmingCharacters(in: .whitespaces).isEmpty {
            workout.title = L("Training", "Workout")
        }
        RecordRecalculator.recompute(finished)
        try? context.save()
        // Ein vergangenes Training hat sich geändert: XP, Statistik und Rekorde neu berechnen.
        ProgressCache.shared.invalidate()
    }

    private func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

// MARK: - Karte pro Übung

struct ExerciseEditCard: View {
    @Bindable var item: WorkoutExercise
    let index: Int
    let total: Int
    var onMove: (Int) -> Void
    var onDelete: () -> Void

    @Environment(\.modelContext) private var context
    @State private var confirmDelete = false

    var body: some View {
        let sets = item.orderedSets

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(Names.show(item.name))
                        .font(.system(size: 17, weight: .heavy))
                        .foregroundStyle(Theme.fg)
                        .lineLimit(1)
                    Text(Names.show(item.muscle))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                }
                Spacer()
                iconButton("chevron.up", label: L("Nach oben", "Move up"), disabled: index == 0) { onMove(-1) }
                iconButton("chevron.down", label: L("Nach unten", "Move down"), disabled: index == total - 1) { onMove(1) }
                iconButton("trash", label: L("Übung entfernen", "Remove exercise"), disabled: false, tint: Theme.muted) {
                    confirmDelete = true
                }
                .confirmationDialog(L("Übung entfernen?", "Remove exercise?"), isPresented: $confirmDelete, titleVisibility: .visible) {
                    Button(L("Entfernen", "Remove"), role: .destructive) { onDelete() }
                    Button(L("Abbrechen", "Cancel"), role: .cancel) {}
                }
            }

            HStack {
                Text(L("Satz", "Set")).frame(width: 34, alignment: .leading)
                Text("kg").frame(maxWidth: .infinity, alignment: .leading)
                Text(L("Wdh.", "Reps")).frame(width: 64, alignment: .leading)
                Spacer().frame(width: 36)
            }
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(Theme.muted)
            .padding(.top, 4)

            ForEach(Array(sets.enumerated()), id: \.element.id) { number, set in
                SetEditRow(set: set, number: number + 1) {
                    deleteSet(set)
                }
            }

            Button {
                addSet()
            } label: {
                Label(L("Satz hinzufügen", "Add set"), systemImage: "plus")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity, minHeight: 40)
            }
            .buttonStyle(.plain)
        }
        .glassCard(padding: 14)
    }

    private func iconButton(_ systemImage: String, label: String, disabled: Bool, tint: Color = Theme.fg, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 36, height: 36)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.track))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.35 : 1)
        .accessibilityLabel(label)
    }

    private func addSet() {
        let last = item.orderedSets.last
        let set = SetEntry(
            index: (last?.index ?? -1) + 1,
            weight: last?.weight ?? SeedData.startWeight(for: item.name),
            reps: last?.reps ?? 8,
            done: true,
            completedAt: last?.completedAt ?? item.workout?.startedAt
        )
        // Getrennte Seiten vom letzten Satz übernehmen.
        set.rightWeight = last?.rightWeight
        set.rightReps = last?.rightReps
        withAnimation(.snappy) {
            item.sets.append(set)
        }
        Haptics.tap()
    }

    private func deleteSet(_ set: SetEntry) {
        withAnimation(.snappy) {
            item.sets.removeAll { $0 === set }
            context.delete(set)
            for (index, entry) in item.orderedSets.enumerated() {
                entry.index = index
            }
        }
        Haptics.tap()
    }
}

// MARK: - Zeile pro Satz

struct SetEditRow: View {
    @Bindable var set: SetEntry
    let number: Int
    var onDelete: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Text("\(number)")
                .font(.system(size: 13, weight: .heavy))
                .foregroundStyle(set.isRecord ? Color(red: 0.16, green: 0.10, blue: 0) : Theme.muted)
                .frame(width: 28, height: 28)
                .background(Circle().fill(set.isRecord ? Theme.gold : Theme.track))
                .frame(width: 34, alignment: .leading)
                .accessibilityLabel(set.isRecord ? L("Satz \(number), Rekord", "Set \(number), record") : L("Satz \(number)", "Set \(number)"))

            TextField("0", value: $set.weight, format: .number.precision(.fractionLength(0...2)).locale(AppLanguage.locale))
                .keyboardType(.decimalPad)
                .font(.system(size: 17, weight: .bold))
                .monospacedDigit()
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.track))
                .accessibilityLabel(L("Gewicht in Kilogramm, Satz \(number)", "Weight in kilograms, set \(number)"))
                .onChange(of: set.weight) { _, new in
                    let clamped = InputLimits.weight(new)
                    if clamped != new { set.weight = clamped }
                }

            TextField("0", value: $set.reps, format: .number)
                .keyboardType(.numberPad)
                .font(.system(size: 17, weight: .bold))
                .monospacedDigit()
                .padding(.horizontal, 10)
                .frame(width: set.isSplit ? 52 : 64, height: 40)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.track))
                .overlay(alignment: .topTrailing) { if set.isSplit { sideTag("L") } }
                .accessibilityLabel(set.isSplit
                                    ? L("Wiederholungen links, Satz \(number)", "Reps left, set \(number)")
                                    : L("Wiederholungen, Satz \(number)", "Reps, set \(number)"))
                .onChange(of: set.reps) { _, new in
                    let clamped = InputLimits.reps(new)
                    if clamped != new { set.reps = clamped }
                }

            // Satz mit getrennten Seiten: zweites Feld für rechts.
            if set.isSplit {
                TextField("0", value: rightReps, format: .number)
                    .keyboardType(.numberPad)
                    .font(.system(size: 17, weight: .bold))
                    .monospacedDigit()
                    .padding(.horizontal, 10)
                    .frame(width: 52, height: 40)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.track))
                    .overlay(alignment: .topTrailing) { sideTag("R") }
                    .accessibilityLabel(L("Wiederholungen rechts, Satz \(number)", "Reps right, set \(number)"))
            }

            Button(action: onDelete) {
                Image(systemName: "minus.circle.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(Theme.muted)
                    .frame(width: 36, height: 40)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L("Satz \(number) löschen", "Delete set \(number)"))

        }
        // Gewicht gilt bei getrennten Seiten für beide Seiten (so wie im Lift-Fenster).
        .onChange(of: set.weight) { _, new in
            if set.isSplit { set.rightWeight = new }
        }
    }

    /// Wiederholungen rechts, auf 1–200 begrenzt.
    private var rightReps: Binding<Int> {
        Binding(
            get: { set.rightReps ?? set.reps },
            set: { set.rightReps = InputLimits.reps($0) }
        )
    }

    /// Kleines „L“ / „R“ in der Ecke des Feldes.
    private func sideTag(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 9, weight: .heavy))
            .foregroundStyle(Theme.muted)
            .padding(4)
            .accessibilityHidden(true)
    }
}
