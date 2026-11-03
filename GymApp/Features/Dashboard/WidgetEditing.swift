//
//  WidgetEditing.swift
//
//  Wackel-Modus des Heute-Tabs (Joshi, 03.11.2026), wie Widgets auf dem iPhone-Homescreen:
//  lange auf ein Widget drücken, dann wackeln alle; „−“ entfernt, Pfeile oder Ziehen verschieben,
//  „+“ öffnet die Galerie.
//  Mit „Bewegung reduzieren“ wackelt nichts, nur das „−“ erscheint.
//

import SwiftUI

/// Hülle um jedes Widget. Im Wackel-Modus sind Antippen und Knöpfe im Widget aus, damit nichts versehentlich öffnet.
struct EditableWidget<Content: View>: View {
    let widget: DashboardWidget
    let isEditing: Bool
    var onEnterEdit: () -> Void
    var onRemove: () -> Void
    /// Ein anderes Widget wurde auf dieses gezogen und soll davor stehen.
    var onDrop: (DashboardWidget) -> Void
    /// Einen Platz nach vorn bzw. hinten. `nil` = geht nicht (erstes bzw. letztes Widget).
    var onMoveUp: (() -> Void)?
    var onMoveDown: (() -> Void)?
    let content: Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var wiggle = false

    init(widget: DashboardWidget, isEditing: Bool, onEnterEdit: @escaping () -> Void, onRemove: @escaping () -> Void,
         onDrop: @escaping (DashboardWidget) -> Void, onMoveUp: (() -> Void)?, onMoveDown: (() -> Void)?,
         @ViewBuilder content: () -> Content) {
        self.widget = widget
        self.isEditing = isEditing
        self.onEnterEdit = onEnterEdit
        self.onRemove = onRemove
        self.onDrop = onDrop
        self.onMoveUp = onMoveUp
        self.onMoveDown = onMoveDown
        self.content = content()
    }

    var body: some View {
        if isEditing {
            content
                .allowsHitTesting(false)
                .rotationEffect(.degrees(reduceMotion ? 0 : (wiggle ? 1.0 : -1.0)))
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.13).repeatForever(autoreverses: true), value: wiggle)
                .overlay(alignment: .topLeading) { removeButton }
                .overlay(alignment: .topTrailing) { moveButtons }
                .contentShape(Rectangle())
                .draggable(widget.rawValue)
                .dropDestination(for: String.self) { items, _ in
                    guard let raw = items.first, let moved = DashboardWidget(rawValue: raw), moved != widget else { return false }
                    onDrop(moved)
                    return true
                }
                .onAppear {
                    // Leicht versetzt starten, damit nicht alle im Gleichtakt wackeln.
                    let delay = Double(DashboardWidget.allCases.firstIndex(of: widget) ?? 0) * 0.03
                    DispatchQueue.main.asyncAfter(deadline: .now() + delay) { wiggle = true }
                }
                .onDisappear { wiggle = false }
                .accessibilityAction(named: L("Entfernen", "Remove")) { onRemove() }
                .accessibilityAction(named: L("Nach vorn", "Move up")) { onMoveUp?() }
                .accessibilityAction(named: L("Nach hinten", "Move down")) { onMoveDown?() }
        } else {
            content
                .onLongPressGesture(minimumDuration: 0.45) {
                    Haptics.medium()
                    onEnterEdit()
                }
        }
    }

    /// Pfeile oben rechts: ein Platz nach vorn oder hinten. Verlässlicher als Ziehen in einer scrollenden Seite.
    private var moveButtons: some View {
        HStack(spacing: 2) {
            moveButton("chevron.left", label: L("\(widget.title) nach vorn", "Move \(widget.title) up"), action: onMoveUp)
            moveButton("chevron.right", label: L("\(widget.title) nach hinten", "Move \(widget.title) down"), action: onMoveDown)
        }
        .padding(3)
        .background(Capsule().fill(Color(white: 0.35)))
        .offset(x: 6, y: -10)
    }

    private func moveButton(_ symbol: String, label: String, action: (() -> Void)?) -> some View {
        Button {
            Haptics.tap()
            action?()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .heavy))
                .foregroundStyle(Color.white.opacity(action == nil ? 0.3 : 1))
                .frame(width: 32, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(action == nil)
        .accessibilityLabel(label)
    }

    private var removeButton: some View {
        Button {
            Haptics.tap()
            onRemove()
        } label: {
            Image(systemName: "minus.circle.fill")
                .font(.system(size: 24, weight: .bold))
                .symbolRenderingMode(.palette)
                .foregroundStyle(Color.white, Color(white: 0.35))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .offset(x: -14, y: -14)
        .accessibilityLabel(L("\(widget.title) entfernen", "Remove \(widget.title)"))
    }
}

/// Galerie aller Widgets, die gerade nicht auf dem Heute-Tab stehen.
struct WidgetGalleryView: View {
    let available: [DashboardWidget]
    /// Übungen mit Gewicht, häufigste zuerst. Für die Übungswahl der Kraftkurve.
    let trackedExercises: [String]
    var onAdd: (DashboardWidget) -> Void

    @Environment(\.dismiss) private var dismiss
    @AppStorage(DashboardLayout.strengthExerciseKey) private var strengthExercise = ""
    @AppStorage(DashboardLayout.widgetsKey) private var widgetsRaw = DashboardLayout.defaultWidgets

    var body: some View {
        NavigationStack {
            ZStack {
                GlowBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        if available.isEmpty {
                            Text(L("Alle Widgets stehen schon auf deinem Heute-Tab.", "All widgets are already on your Today tab."))
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(Theme.muted)
                                .frame(maxWidth: .infinity, minHeight: 120)
                                .glassCard(padding: 16)
                        }
                        ForEach(available) { widget in
                            row(widget)
                        }
                        if !trackedExercises.isEmpty {
                            exerciseSection
                                .padding(.top, 10)
                        }

                        Button {
                            Haptics.tap()
                            withAnimation(.snappy) { widgetsRaw = DashboardLayout.defaultWidgets }
                            dismiss()
                        } label: {
                            Text(L("Standard wiederherstellen", "Restore default"))
                                .font(.system(size: 14, weight: .bold))
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(Theme.muted)
                        .padding(.top, 10)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle(L("Widget hinzufügen", "Add widget"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Fertig", "Done")) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func row(_ widget: DashboardWidget) -> some View {
        Button {
            Haptics.tap()
            onAdd(widget)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: widget.symbol)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Theme.ember)
                    .frame(width: 44, height: 44)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.emberSoft))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(widget.title)
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundStyle(Theme.fg)
                    Text(widget.detail)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Text(widget.sizeLabel)
                    .font(.system(size: 11, weight: .heavy))
                    .foregroundStyle(Theme.muted)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Theme.track))
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Theme.ember)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .glassCard(radius: 22, padding: 12)
        .accessibilityLabel(L("\(widget.title) hinzufügen", "Add \(widget.title)"))
        .accessibilityHint(widget.detail)
    }

    /// Übung der Kraftkurve. Eine Übung, die es nicht mehr gibt, zählt als „häufigste“.
    private var exerciseSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle(title: L("Kraftkurve", "Strength curve"))
            HStack {
                Text(L("Übung", "Exercise"))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.fg)
                Spacer(minLength: 8)
                Picker(L("Übung", "Exercise"), selection: Binding(
                    get: { trackedExercises.contains(strengthExercise) ? strengthExercise : "" },
                    set: { strengthExercise = $0 }
                )) {
                    Text(L("Häufigste Übung", "Most frequent")).tag("")
                    ForEach(trackedExercises, id: \.self) { name in
                        Text(Names.show(name)).tag(name)
                    }
                }
                .pickerStyle(.menu)
                .tint(Theme.ember)
            }
            .frame(minHeight: 44)
            .glassCard(padding: 12)
        }
    }
}
