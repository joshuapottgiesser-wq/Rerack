//
//  WorkoutOverviewView.swift
//
//  Übersicht des laufenden Trainings: Name ändern, Übungen hinzufügen, verschieben, entfernen,
//  als Vorlage speichern, abschließen oder verwerfen. Enthält außerdem `FlowLayout` für umbrechende Chips.
//

import SwiftUI
import SwiftData

/// Übersicht des laufenden Trainings: Übungen hinzufügen, verschieben, entfernen.
struct WorkoutOverviewView: View {
    @Bindable var workout: Workout
    let history: [Workout]
    var onOpen: (WorkoutExercise) -> Void
    var onFinish: () -> Void
    var onDiscard: () -> Void

    @Environment(\.modelContext) private var context
    @Environment(WorkoutCoordinator.self) private var coordinator

    @State private var showPicker = false
    @State private var confirmFinish = false
    @State private var confirmDiscard = false
    @State private var showSaveTemplate = false
    @State private var templateName = ""
    /// Übung mit erledigten Sätzen, die nach Rückfrage gelöscht werden soll.
    @State private var itemToRemove: WorkoutExercise?

    var body: some View {
        let items = workout.orderedItems
        let next = workout.nextOpenItem

        ZStack {
            GlowBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    header(count: items.count)

                    TogetherPartnerBar()

                    if items.isEmpty {
                        emptyState
                    } else {
                        VStack(spacing: 8) {
                            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                                row(item: item, index: index, total: items.count, isActive: item === next && item.isStarted)
                            }
                        }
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
                            // Ganze Fläche antippbar, nicht nur Text und Symbol (Joshi, 27.10.2026).
                            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    // Cardio im Training (Joshi, 27.10.2026): Timer oder Hinweis auf Uhr/Apple Health.
                    // Unter „Übung hinzufügen“, weil Gym-Übungen die Hauptsache bleiben.
                    CardioCard(workoutStart: workout.startedAt)

                    // Train Together: Einladen, solange keine Sitzung läuft.
                    if !TogetherService.shared.isInSession {
                        TogetherInviteRow(title: workout.title)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
        }
        .safeAreaInset(edge: .bottom) {
            bottomAction(next: next, hasItems: !items.isEmpty)
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showPicker) {
            ExercisePickerSheet(workout: workout, history: history)
        }
        .confirmationDialog(L("Training beenden?", "Finish workout?"), isPresented: $confirmFinish, titleVisibility: .visible) {
            Button(L("Training abschließen", "Finish workout")) { onFinish() }
            Button(L("Weiter trainieren", "Keep training"), role: .cancel) {}
        } message: {
            Text(L("Offene Sätze werden nicht gespeichert.", "Open sets will not be saved."))
        }
        .confirmationDialog(
            L("Übung entfernen?", "Remove exercise?"),
            isPresented: Binding(get: { itemToRemove != nil }, set: { if !$0 { itemToRemove = nil } }),
            titleVisibility: .visible,
            presenting: itemToRemove
        ) { item in
            Button(L("Entfernen", "Remove"), role: .destructive) { remove(item) }
            Button(L("Abbrechen", "Cancel"), role: .cancel) {}
        } message: { item in
            Text(item.doneSets.count == 1
                 ? L("1 erledigter Satz wird gelöscht.", "1 completed set will be deleted.")
                 : L("\(item.doneSets.count) erledigte Sätze werden gelöscht.", "\(item.doneSets.count) completed sets will be deleted."))
        }
        .confirmationDialog(L("Training verwerfen?", "Discard workout?"), isPresented: $confirmDiscard, titleVisibility: .visible) {
            Button(L("Verwerfen", "Discard"), role: .destructive) { onDiscard() }
            Button(L("Abbrechen", "Cancel"), role: .cancel) {}
        } message: {
            Text(L("Alle Sätze dieses Trainings werden gelöscht.", "All sets of this workout will be deleted."))
        }
        .alert(L("Als Vorlage speichern", "Save as template"), isPresented: $showSaveTemplate) {
            TextField(L("Name", "Name"), text: $templateName)
            Button(L("Speichern", "Save")) { saveTemplate() }
            Button(L("Abbrechen", "Cancel"), role: .cancel) {}
        } message: {
            Text(L("Die aktuelle Reihenfolge der Übungen wird gespeichert.", "The current exercise order will be saved."))
        }
    }

    // MARK: Kopf

    private func header(count: Int) -> some View {
        HStack(spacing: 12) {
            Button {
                coordinator.close()
            } label: {
                Image(systemName: "chevron.down")
            }
            .buttonStyle(IconCircleButtonStyle())
            .accessibilityLabel(L("Minimieren, Training läuft weiter", "Minimize, workout keeps running"))

            VStack(alignment: .leading, spacing: 0) {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(L("Läuft seit ", "Running for ") + Fmt.duration(context.date.timeIntervalSince(workout.startedAt)))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Theme.muted)
                        .monospacedDigit()
                }
                // Name direkt hier eintragen.
                HStack(spacing: 6) {
                    TextField(L("Name des Trainings", "Workout name"), text: titleBinding)
                        .font(AppFont.title(26))
                        .foregroundStyle(Theme.fg)
                        .textInputAutocapitalization(.words)
                        .submitLabel(.done)
                        .lineLimit(1)
                    Image(systemName: "pencil")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Theme.muted)
                        .accessibilityHidden(true)
                }
            }

            Spacer(minLength: 8)

            Menu {
                Button {
                    templateName = workout.title == "Freies Training" ? "" : Names.show(workout.title)
                    showSaveTemplate = true
                } label: {
                    Label(L("Als Vorlage speichern", "Save as template"), systemImage: "square.and.arrow.down")
                }
                .disabled(count == 0)
                Button {
                    confirmFinish = true
                } label: {
                    Label(L("Training abschließen", "Finish workout"), systemImage: "flag.checkered")
                }
                Button(role: .destructive) {
                    confirmDiscard = true
                } label: {
                    Label(L("Training verwerfen", "Discard workout"), systemImage: "trash")
                }
            } label: {
                // Ganzer 44-pt-Kreis antippbar, nicht nur die drei Punkte.
                Image(systemName: "ellipsis")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.fg)
                    .frame(width: 44, height: 44)
                    .liquidGlass(in: Circle(), interactive: true)
                    .contentShape(Circle())
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .accessibilityLabel(L("Mehr", "More"))
        }
    }

    /// „Freies Training“ erscheint als leeres Feld, damit man direkt einen eigenen Namen tippen kann.
    private var titleBinding: Binding<String> {
        Binding(
            get: { workout.title == "Freies Training" ? "" : Names.show(workout.title) },
            set: { newValue in
                let trimmed = String(newValue.prefix(40))
                // Angezeigte englische Standardnamen wieder deutsch speichern (Q4).
                workout.title = trimmed.trimmingCharacters(in: .whitespaces).isEmpty ? "Freies Training" : Names.stored(trimmed)
            }
        )
    }

    // MARK: Leerer Zustand (freies Training)

    private var emptyState: some View {
        let recent = recentExercises()
        return VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 10) {
                Image(systemName: "dumbbell.fill")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(Theme.ember)
                    .frame(width: 56, height: 56)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.emberSoft))
                Text(L("Was trainierst du heute?", "What are you training today?"))
                    .font(.system(size: 19, weight: .heavy))
                    .foregroundStyle(Theme.fg)
                Text(L("Füge Übungen in beliebiger Reihenfolge hinzu. Du kannst sie jederzeit verschieben.", "Add exercises in any order. You can move them anytime."))
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .glassCard(radius: 24, padding: 20)

            if !recent.isEmpty {
                Text(L("Zuletzt trainiert", "Recently trained"))
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.muted)
                FlowLayout(spacing: 8) {
                    ForEach(recent, id: \.self) { name in
                        Button {
                            add(name: name)
                        } label: {
                            Label(Names.show(name), systemImage: "plus")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(Theme.fg)
                                .padding(.horizontal, 14)
                                .frame(height: 40)
                                .liquidGlass(in: Capsule(), interactive: true)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: Zeile

    private func row(item: WorkoutExercise, index: Int, total: Int, isActive: Bool) -> some View {
        let doneCount = item.doneSets.count
        let meta: String
        if item.isComplete {
            meta = Names.show(item.muscle) + " · " + L("fertig", "done")
        } else if item.isStarted {
            meta = Names.show(item.muscle) + " · " + L("\(doneCount) von \(item.sets.count) Sätzen", "\(doneCount) of \(item.sets.count) sets")
        } else {
            meta = Names.show(item.muscle) + " · " + L("\(item.sets.count) Sätze geplant", "\(item.sets.count) sets planned")
        }
        let onlyYou = TogetherService.shared.localOnly.contains(item.name)

        return HStack(spacing: 8) {
            Button {
                onOpen(item)
            } label: {
                HStack(spacing: 12) {
                    // Übungs-Figur mit Nummer bzw. Haken als kleinem Abzeichen unten rechts (Joshi, 10.11.2026)
                    ZStack(alignment: .bottomTrailing) {
                        ExerciseFigureTile(name: item.name, size: 44)
                            .overlay(
                                RoundedRectangle(cornerRadius: 44 * 0.27, style: .continuous)
                                    .strokeBorder(isActive ? Theme.ember : Color.clear, lineWidth: 2)
                            )
                        ZStack {
                            Circle().fill(item.isComplete || isActive ? Theme.ember : Theme.raised)
                            if item.isComplete {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 9, weight: .heavy))
                                    .foregroundStyle(Theme.onAccent)
                            } else {
                                Text("\(index + 1)")
                                    .font(.system(size: 10, weight: .heavy))
                                    .foregroundStyle(isActive ? Theme.onAccent : Theme.muted)
                            }
                        }
                        .frame(width: 19, height: 19)
                        .overlay(Circle().stroke(Theme.solid, lineWidth: 2))
                        .offset(x: 5, y: 5)
                    }
                    .padding(.trailing, 4)
                    .padding(.bottom, 4)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(Names.show(item.name))
                            .font(.system(size: 16, weight: .heavy))
                            .foregroundStyle(Theme.fg)
                            .lineLimit(1)
                        Text(onlyYou ? L("Nur für dich · ", "Just for you · ") + meta : meta)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            smallButton(systemImage: "chevron.up", label: L("\(Names.show(item.name)) nach oben", "Move \(Names.show(item.name)) up"), disabled: index == 0) {
                move(item, by: -1)
            }
            smallButton(systemImage: "chevron.down", label: L("\(Names.show(item.name)) nach unten", "Move \(Names.show(item.name)) down"), disabled: index == total - 1) {
                move(item, by: 1)
            }
            // Immer löschbar, auch mit erledigten Sätzen (z. B. falsche Übung erwischt).
            // Ohne erledigte Sätze sofort, sonst erst nach Rückfrage.
            smallButton(systemImage: "trash", label: L("\(Names.show(item.name)) entfernen", "Remove \(Names.show(item.name))"), disabled: false, tint: Theme.muted) {
                if item.isStarted {
                    itemToRemove = item
                } else {
                    remove(item)
                }
            }
        }
        .padding(.vertical, 10)
        .padding(.leading, 12)
        .padding(.trailing, 10)
        .frame(minHeight: 64)
        // Inhaltskarte: im Training als feste Fläche (`solidCards`), sonst Glas.
        .glassCard(radius: 22, padding: 0)
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Theme.ember, lineWidth: 2)
                .opacity(isActive ? 1 : 0)
        )
    }

    private func smallButton(systemImage: String, label: String, disabled: Bool, tint: Color = Theme.fg, action: @escaping () -> Void) -> some View {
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

    // MARK: Unten

    @ViewBuilder
    private func bottomAction(next: WorkoutExercise?, hasItems: Bool) -> some View {
        if let next {
            Button {
                onOpen(next)
            } label: {
                HStack {
                    Text((next.isStarted ? L("Weiter: ", "Continue: ") : L("Starten: ", "Start: ")) + Names.show(next.name))
                        .lineLimit(1)
                    Spacer()
                    Image(systemName: "arrow.right")
                        .font(.system(size: 18, weight: .heavy))
                        .frame(width: 44, height: 44)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.onAccent.opacity(0.16)))
                }
                .padding(.leading, 22)
                .padding(.trailing, 8)
            }
            .buttonStyle(ChunkyButtonStyle())
        } else if hasItems {
            Button(L("Training abschließen", "Finish workout")) { onFinish() }
                .buttonStyle(ChunkyButtonStyle())
        }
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

    private func add(name: String) {
        let item = WorkoutBuilder.makeItem(order: workout.items.count, name: name, muscle: SeedData.muscle(for: name), history: history)
        withAnimation(.snappy) {
            workout.items.append(item)
        }
        Haptics.tap()
    }

    private func recentExercises() -> [String] {
        var result: [String] = []
        for past in history.sorted(by: { $0.startedAt > $1.startedAt }) {
            for item in past.orderedItems where !result.contains(item.name) {
                result.append(item.name)
            }
            if result.count >= 8 { break }
        }
        let current = Set(workout.items.map(\.name))
        return Array(result.filter { !current.contains($0) }.prefix(6))
    }

    private func saveTemplate() {
        let name = templateName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        let count = (try? context.fetchCount(FetchDescriptor<WorkoutTemplate>())) ?? 0
        context.insert(WorkoutTemplate(name: name, exerciseNames: workout.orderedItems.map(\.name), sortIndex: count))
        try? context.save()
        Haptics.success()
    }
}

/// Einfaches Fließ-Layout für Chips, die umbrechen.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            widest = max(widest, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: proposal.width ?? widest, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
