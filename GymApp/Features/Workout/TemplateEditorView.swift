//
//  TemplateEditorView.swift
//
//  Eigene Vorlage anlegen oder bearbeiten (Joshi, 02.11.2026): Name, Übungen mit Reihenfolge und
//  die Wochentage, an denen die Vorlage vorgeschlagen wird (`WeeklyPlan`). Gespeichert wird erst
//  über „Sichern“. Vergangene Trainings ändern sich nicht, sie haben ihre eigene Kopie der Übungen.
//

import SwiftUI
import SwiftData

struct TemplateEditorView: View {
    /// `nil` legt eine neue Vorlage an.
    let template: WorkoutTemplate?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \WorkoutTemplate.sortIndex) private var templates: [WorkoutTemplate]
    @Query(filter: #Predicate<Workout> { $0.finishedAt != nil }, sort: \Workout.startedAt, order: .reverse)
    private var history: [Workout]
    @AppStorage(WeeklyPlan.key) private var planRaw = ""

    @State private var name: String
    @State private var exercises: [String]
    @State private var days: Set<Int>
    @State private var showPicker = false
    @State private var confirmDelete = false

    private let maxNameLength = 40

    init(template: WorkoutTemplate?) {
        self.template = template
        _name = State(initialValue: template.map { Names.show($0.name) } ?? "")
        _exercises = State(initialValue: template?.exerciseNames ?? [])
        let raw = UserDefaults.standard.string(forKey: WeeklyPlan.key) ?? ""
        _days = State(initialValue: template.map { WeeklyPlan.days(of: $0.name, raw: raw) } ?? [])
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isDuplicate: Bool {
        templates.contains { other in
            other !== template && Names.show(other.name).caseInsensitiveCompare(trimmedName) == .orderedSame
        }
    }

    private var canSave: Bool {
        !trimmedName.isEmpty && !isDuplicate && !exercises.isEmpty
    }

    var body: some View {
        NavigationStack {
            ZStack {
                GlowBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        nameSection
                        exercisesSection
                        daysSection
                        if template != nil {
                            deleteButton
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle(template == nil ? L("Neue Vorlage", "New template") : L("Vorlage bearbeiten", "Edit template"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Abbrechen", "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Sichern", "Save")) { save() }
                        .disabled(!canSave)
                }
            }
            .sheet(isPresented: $showPicker) {
                ExerciseLibraryPicker(
                    addedNames: Set(exercises),
                    history: history,
                    addedLabel: { L("\($0) ist in der Vorlage", "\($0) is in the template") },
                    onToggle: { toggle($0.name) },
                    onCreate: { exercise in
                        if !exercises.contains(exercise.name) {
                            exercises.append(exercise.name)
                        }
                    }
                )
            }
            .confirmationDialog(L("Vorlage löschen?", "Delete template?"), isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(L("Löschen", "Delete"), role: .destructive) { delete() }
            } message: {
                Text(L("Deine bisherigen Trainings bleiben erhalten.", "Your past workouts are kept."))
            }
        }
        .presentationDetents([.large])
    }

    // MARK: Name

    private var nameSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle(title: L("Name", "Name"))
            TextField(L("z. B. Oberkörper schwer", "e.g. Heavy upper body"), text: $name)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Theme.fg)
                .textInputAutocapitalization(.sentences)
                .submitLabel(.done)
                .frame(minHeight: 44)
                .onChange(of: name) { _, new in
                    if new.count > maxNameLength { name = String(new.prefix(maxNameLength)) }
                }
                .padding(.horizontal, 6)
                .glassCard(padding: 8)
            if isDuplicate {
                Text(L("Diesen Namen hat schon eine andere Vorlage.", "Another template already has this name."))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.goldInk)
            }
        }
    }

    // MARK: Übungen

    private var exercisesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle(title: L("Übungen", "Exercises"), detail: exercises.isEmpty ? nil : "\(exercises.count)")
                .padding(.top, 8)
            VStack(spacing: 0) {
                ForEach(Array(exercises.enumerated()), id: \.element) { index, exercise in
                    exerciseRow(exercise, index: index)
                    Divider()
                }
                Button {
                    Haptics.tap()
                    showPicker = true
                } label: {
                    Label(L("Übung hinzufügen", "Add exercise"), systemImage: "plus.circle.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Theme.ember)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .glassCard(padding: 12)
        }
    }

    private func exerciseRow(_ exercise: String, index: Int) -> some View {
        HStack(spacing: 2) {
            Text(Names.show(exercise))
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.fg)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Spacer(minLength: 4)
            rowButton(symbol: "chevron.up", label: L("\(Names.show(exercise)) nach oben", "Move \(Names.show(exercise)) up"), enabled: index > 0) {
                exercises.swapAt(index, index - 1)
            }
            rowButton(symbol: "chevron.down", label: L("\(Names.show(exercise)) nach unten", "Move \(Names.show(exercise)) down"), enabled: index < exercises.count - 1) {
                exercises.swapAt(index, index + 1)
            }
            rowButton(symbol: "xmark", label: L("\(Names.show(exercise)) entfernen", "Remove \(Names.show(exercise))"), enabled: true) {
                exercises.remove(at: index)
            }
        }
        .frame(minHeight: 48)
    }

    private func rowButton(symbol: String, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .heavy))
                .foregroundStyle(enabled ? Theme.fg : Theme.trackStrong)
                .frame(width: 38, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    private func toggle(_ exercise: String) {
        if let index = exercises.firstIndex(of: exercise) {
            exercises.remove(at: index)
        } else {
            exercises.append(exercise)
        }
        Haptics.tap()
    }

    // MARK: Wochentage

    private var daysSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle(title: L("Vorschlagen am", "Suggest on"))
                .padding(.top, 8)
            HStack(spacing: 6) {
                ForEach(0..<7, id: \.self) { day in
                    dayButton(day)
                }
            }
            ForEach(conflicts, id: \.day) { conflict in
                Text(L("\(WeeklyPlan.fullLabel(conflict.day)) gehört bisher zu „\(Names.show(conflict.name))“ und wechselt beim Sichern hierher.",
                       "\(WeeklyPlan.fullLabel(conflict.day)) currently belongs to “\(Names.show(conflict.name))” and moves here when you save."))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.goldInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(L("Nur ein Vorschlag an dem Tag. Du kannst jederzeit etwas anderes oder gar nichts trainieren, das kostet nichts.",
                   "Just a suggestion for that day. You can always train something else or nothing at all, it costs you nothing."))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func dayButton(_ day: Int) -> some View {
        let selected = days.contains(day)
        return Button {
            Haptics.tap()
            if selected {
                days.remove(day)
            } else {
                days.insert(day)
            }
        } label: {
            Text(WeeklyPlan.shortLabel(day))
                .font(.system(size: 14, weight: .heavy))
                .foregroundStyle(selected ? Theme.onAccent : Theme.fg)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(selected ? Theme.ember : Theme.track))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(WeeklyPlan.fullLabel(day))
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    /// Gewählte Tage, die im Plan gerade zu einer anderen Vorlage gehören.
    private var conflicts: [(day: Int, name: String)] {
        let plan = WeeklyPlan.days(from: planRaw)
        return days.sorted().compactMap { day in
            guard let planned = plan[day], planned != template?.name else { return nil }
            return (day: day, name: planned)
        }
    }

    // MARK: Löschen und Sichern

    private var deleteButton: some View {
        Button(role: .destructive) {
            confirmDelete = true
        } label: {
            Text(L("Vorlage löschen", "Delete template"))
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Color.red)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.top, 12)
    }

    private func delete() {
        guard let template else { return }
        WeeklyPlan.remove(template.name)
        context.delete(template)
        try? context.save()
        dismiss()
    }

    private func save() {
        guard canSave else { return }
        // Standard-Vorlagen sind deutsch gespeichert und werden englisch nur angezeigt.
        let storedName = Names.stored(trimmedName)
        if let template {
            if template.name != storedName {
                WeeklyPlan.rename(template.name, to: storedName)
                template.name = storedName
            }
            template.exerciseNames = exercises
        } else {
            let nextIndex = (templates.map(\.sortIndex).max() ?? -1) + 1
            context.insert(WorkoutTemplate(name: storedName, exerciseNames: exercises, sortIndex: nextIndex))
        }
        WeeklyPlan.assign(days: days, to: storedName)
        try? context.save()
        Haptics.success()
        dismiss()
    }
}
