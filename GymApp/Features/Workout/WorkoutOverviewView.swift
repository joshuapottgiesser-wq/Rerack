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

    var body: some View {
        let items = workout.orderedItems
        let next = workout.nextOpenItem

        ZStack {
            GlowBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    header(count: items.count)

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
                        Label("Übung hinzufügen", systemImage: "plus")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(Theme.fg)
                            .frame(maxWidth: .infinity, minHeight: 56)
                            .overlay(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .strokeBorder(Theme.trackStrong, style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                            )
                    }
                    .buttonStyle(.plain)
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
        .confirmationDialog("Training beenden?", isPresented: $confirmFinish, titleVisibility: .visible) {
            Button("Training abschließen") { onFinish() }
            Button("Weiter trainieren", role: .cancel) {}
        } message: {
            Text("Offene Sätze werden nicht gespeichert.")
        }
        .confirmationDialog("Training verwerfen?", isPresented: $confirmDiscard, titleVisibility: .visible) {
            Button("Verwerfen", role: .destructive) { onDiscard() }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Alle Sätze dieses Trainings werden gelöscht.")
        }
        .alert("Als Vorlage speichern", isPresented: $showSaveTemplate) {
            TextField("Name", text: $templateName)
            Button("Speichern") { saveTemplate() }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Die aktuelle Reihenfolge der Übungen wird gespeichert.")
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
            .accessibilityLabel("Minimieren, Training läuft weiter")

            VStack(alignment: .leading, spacing: 0) {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text("Läuft seit \(Fmt.duration(context.date.timeIntervalSince(workout.startedAt)))")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Theme.muted)
                        .monospacedDigit()
                }
                Text(workout.title)
                    .font(AppFont.title(26))
                    .foregroundStyle(Theme.fg)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Menu {
                Button {
                    templateName = workout.title == "Freies Training" ? "" : workout.title
                    showSaveTemplate = true
                } label: {
                    Label("Als Vorlage speichern", systemImage: "square.and.arrow.down")
                }
                .disabled(count == 0)
                Button {
                    confirmFinish = true
                } label: {
                    Label("Training abschließen", systemImage: "flag.checkered")
                }
                Button(role: .destructive) {
                    confirmDiscard = true
                } label: {
                    Label("Training verwerfen", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
            }
            .buttonStyle(IconCircleButtonStyle())
            .accessibilityLabel("Mehr")
        }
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
                Text("Was trainierst du heute?")
                    .font(.system(size: 19, weight: .heavy))
                    .foregroundStyle(Theme.fg)
                Text("Füge Übungen in beliebiger Reihenfolge hinzu. Du kannst sie jederzeit verschieben.")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .glassCard(radius: 24, padding: 20)

            if !recent.isEmpty {
                Text("Zuletzt trainiert")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.muted)
                FlowLayout(spacing: 8) {
                    ForEach(recent, id: \.self) { name in
                        Button {
                            add(name: name)
                        } label: {
                            Label(name, systemImage: "plus")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(Theme.fg)
                                .padding(.horizontal, 14)
                                .frame(height: 40)
                                .background(Capsule().fill(.ultraThinMaterial).overlay(Capsule().fill(Theme.glassTint)))
                                .overlay(Capsule().strokeBorder(Theme.glassStroke, lineWidth: 1))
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
            meta = "\(item.muscle) · fertig"
        } else if item.isStarted {
            meta = "\(item.muscle) · \(doneCount) von \(item.sets.count) Sätzen"
        } else {
            meta = "\(item.muscle) · \(item.sets.count) Sätze geplant"
        }

        return HStack(spacing: 8) {
            Button {
                onOpen(item)
            } label: {
                HStack(spacing: 10) {
                    ZStack {
                        Circle().fill(item.isComplete ? Theme.ember : (isActive ? Theme.emberSoft : Theme.track))
                        if item.isComplete {
                            Image(systemName: "checkmark")
                                .font(.system(size: 12, weight: .heavy))
                                .foregroundStyle(.white)
                        } else {
                            Text("\(index + 1)")
                                .font(.system(size: 13, weight: .heavy))
                                .foregroundStyle(isActive ? Theme.fg : Theme.muted)
                        }
                    }
                    .frame(width: 28, height: 28)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.name)
                            .font(.system(size: 16, weight: .heavy))
                            .foregroundStyle(Theme.fg)
                            .lineLimit(1)
                        Text(meta)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            smallButton(systemImage: "chevron.up", label: "\(item.name) nach oben", disabled: index == 0) {
                move(item, by: -1)
            }
            smallButton(systemImage: "chevron.down", label: "\(item.name) nach unten", disabled: index == total - 1) {
                move(item, by: 1)
            }
            if !item.isStarted {
                smallButton(systemImage: "trash", label: "\(item.name) entfernen", disabled: false, tint: Theme.muted) {
                    remove(item)
                }
            }
        }
        .padding(.vertical, 10)
        .padding(.leading, 12)
        .padding(.trailing, 10)
        .frame(minHeight: 64)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.glassTint))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(isActive ? Theme.ember : Theme.glassStroke, lineWidth: isActive ? 2 : 1)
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
                    Text((next.isStarted ? "Weiter: " : "Starten: ") + next.name)
                        .lineLimit(1)
                    Spacer()
                    Image(systemName: "arrow.right")
                        .font(.system(size: 18, weight: .heavy))
                        .frame(width: 44, height: 44)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.22)))
                }
                .padding(.leading, 22)
                .padding(.trailing, 8)
            }
            .buttonStyle(ChunkyButtonStyle())
        } else if hasItems {
            Button("Training abschließen") { onFinish() }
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
