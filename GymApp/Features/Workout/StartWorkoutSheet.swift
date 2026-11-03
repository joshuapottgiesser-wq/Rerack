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
    @AppStorage(WeeklyPlan.key) private var planRaw = ""
    /// Vorlage im Editor. Neue Vorlagen laufen über `showNewTemplate`.
    @State private var editing: WorkoutTemplate?
    @State private var showNewTemplate = false
    @State private var showTogether = false

    /// Vorlage des Tages. Weg, sobald heute ein volles Training geschafft ist: Dann ist der Vorschlag erledigt.
    private var suggestion: WorkoutTemplate? {
        let calendar = Calendar.current
        let doneToday = history
            .prefix { calendar.isDateInToday($0.startedAt) }
            .contains { $0.doneSetCount >= XP.minSetsForWorkout }
        guard !doneToday else { return nil }
        return WeeklyPlan.template(forWeekday: WeeklyPlan.todayIndex, raw: planRaw, in: templates)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                GlowBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        CrewLiveCard()

                        if let suggestion {
                            TodaySuggestionCard(template: suggestion) {
                                start(title: suggestion.name, names: suggestion.exerciseNames)
                            }
                        }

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
                            templateRow(template)
                        }

                        Button {
                            Haptics.tap()
                            showNewTemplate = true
                        } label: {
                            Label(L("Neue Vorlage", "New template"), systemImage: "plus.circle.fill")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(Theme.ember)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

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
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Haptics.tap()
                        showTogether = true
                    } label: {
                        Label(L("Zusammen", "Together"), systemImage: "person.2.fill")
                            .labelStyle(.titleAndIcon)
                            .font(.system(size: 14, weight: .heavy))
                    }
                    .tint(Theme.data)
                    .accessibilityLabel(L("Zusammen trainieren", "Train together"))
                }
            }
            .sheet(isPresented: $showTogether) {
                TogetherStartSheet()
            }
            // Live-Status der Crew frisch holen, ohne CloudKit zu fragen, wenn es keine Crew gibt.
            .task {
                await CrewService.shared.refreshIfHasCrews(minimumAge: 60)
            }
            .sheet(item: $editing) { template in
                TemplateEditorView(template: template)
            }
            .sheet(isPresented: $showNewTemplate) {
                TemplateEditorView(template: nil)
            }
        }
    }

    /// Antippen der Zeile startet die Vorlage, der Stift daneben öffnet den Editor.
    private func templateRow(_ template: WorkoutTemplate) -> some View {
        var seen = Set<String>()
        let muscles = template.exerciseNames
            .map { SeedData.muscle(for: $0) }
            .filter { seen.insert($0).inserted }
        let days = WeeklyPlan.days(of: template.name, raw: planRaw).sorted()
        return HStack(spacing: 4) {
            Button {
                start(title: template.name, names: template.exerciseNames)
            } label: {
                HStack(spacing: 12) {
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
                        if !days.isEmpty {
                            Text(days.map { WeeklyPlan.shortLabel($0) }.joined(separator: " · "))
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Theme.ember)
                                .accessibilityLabel(L("Vorschlag am ", "Suggested on ") + days.map { WeeklyPlan.fullLabel($0) }.joined(separator: ", "))
                        }
                    }
                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                Haptics.tap()
                editing = template
            } label: {
                Image(systemName: "pencil")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.muted)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L("\(Names.show(template.name)) bearbeiten", "Edit \(Names.show(template.name))"))
        }
        .glassCard(radius: 22, padding: 14)
    }

    private func start(title: String, names: [String]) {
        let workout = WorkoutBuilder.makeWorkout(title: title, names: names, history: history, context: context)
        // Schließt das Fenster selbst (ohne Animation) und öffnet danach sofort das Training.
        coordinator.begin(workout)
    }
}
