//
//  WidgetEditing.swift
//
//  Wackel-Modus des Heute-Tabs (Joshi, 03.11.2026), wie Widgets auf dem iPhone-Homescreen:
//  lange auf ein Widget drücken, dann wackeln alle; „−“ entfernt, Ziehen oder Pfeile verschieben,
//  „+“ öffnet die Galerie.
//  Ziehen wie auf dem Homescreen (Joshi, 05.11.2026): Widget kurz halten, dann ziehen. Es hängt am Finger,
//  die anderen rücken live zur Seite, am oberen und unteren Rand scrollt die Seite mit.
//  Mit „Bewegung reduzieren“ wackelt nichts, nur das „−“ erscheint.
//

import SwiftUI

/// Hülle um jedes Widget. Im Wackel-Modus sind Antippen und Knöpfe im Widget aus, damit nichts versehentlich öffnet.
/// Das Ziehen selbst hängt nicht hier, sondern am ganzen Seiteninhalt (`WidgetDragModel`).
struct EditableWidget<Content: View>: View {
    let widget: DashboardWidget
    let isEditing: Bool
    /// Hängt gerade am Finger. Dann bleibt hier nur ein gestrichelter Platzhalter stehen.
    let isLifted: Bool
    var onEnterEdit: () -> Void
    var onRemove: () -> Void
    /// Position im Seiteninhalt, damit das Ziehen weiß, worüber der Finger gerade ist.
    var onFrame: (CGRect) -> Void
    /// Einen Platz nach vorn bzw. hinten. `nil` = geht nicht (erstes bzw. letztes Widget).
    var onMoveUp: (() -> Void)?
    var onMoveDown: (() -> Void)?
    let content: Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var wiggle = false

    init(widget: DashboardWidget, isEditing: Bool, isLifted: Bool, onEnterEdit: @escaping () -> Void,
         onRemove: @escaping () -> Void, onFrame: @escaping (CGRect) -> Void,
         onMoveUp: (() -> Void)?, onMoveDown: (() -> Void)?, @ViewBuilder content: () -> Content) {
        self.widget = widget
        self.isEditing = isEditing
        self.isLifted = isLifted
        self.onEnterEdit = onEnterEdit
        self.onRemove = onRemove
        self.onFrame = onFrame
        self.onMoveUp = onMoveUp
        self.onMoveDown = onMoveDown
        self.content = content()
    }

    var body: some View {
        if isEditing {
            content
                .allowsHitTesting(false)
                .opacity(isLifted ? 0 : 1)
                .overlay {
                    if isLifted {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(Theme.muted.opacity(0.45), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                    }
                }
                .onGeometryChange(for: CGRect.self) { proxy in
                    proxy.frame(in: .named(WidgetDragModel.contentSpace))
                } action: { frame in
                    onFrame(frame)
                }
                .rotationEffect(.degrees(reduceMotion || isLifted ? 0 : (wiggle ? 1.0 : -1.0)))
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.13).repeatForever(autoreverses: true), value: wiggle)
                .overlay(alignment: .topLeading) {
                    if !isLifted { removeButton }
                }
                .overlay(alignment: .topTrailing) {
                    if !isLifted { moveButtons }
                }
                .contentShape(Rectangle())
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

    /// Pfeile oben rechts: ein Platz nach vorn oder hinten. Bleiben neben dem Ziehen als einfacher Weg.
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

/// Ziehen im Wackel-Modus (Joshi, 05.11.2026). Kurz halten (0,2 s), dann ziehen: Das Widget hängt am Finger
/// (`LiftedWidget`), an seinem Platz bleibt ein Platzhalter. Kommt der Finger über ein anderes Widget, rückt das
/// gezogene an dessen Stelle, die anderen weichen aus. Am oberen und unteren Rand scrollt die Seite mit.
/// Ein schneller Wisch scrollt wie gewohnt, weil das Halten dann nicht zustande kommt.
///
/// Die Geste hängt am ganzen Seiteninhalt, nicht am einzelnen Widget: Beim Umsortieren baut SwiftUI die Reihen neu,
/// eine Geste am Widget würde dabei abbrechen. Positionen, die sich beim Scrollen ständig ändern, sind deshalb
/// nicht beobachtet, sonst würde das ganze Dashboard bei jedem Scroll-Schritt neu gezeichnet.
@MainActor @Observable
final class WidgetDragModel {
    /// Koordinaten des Seiteninhalts (scrollt mit) und des sichtbaren Bereichs (steht fest).
    nonisolated static let contentSpace = "dashboardContent"
    nonisolated static let viewportSpace = "dashboardViewport"
    /// Ganz oben auf der Seite, Ziel fürs Hochscrollen über das erste Widget hinaus.
    nonisolated static let topID = "dashboardTop"

    /// Widget am Finger.
    private(set) var dragging: DashboardWidget?
    /// Lange genug gehalten. Sperrt das Scrollen, bis der Finger losgelassen wird.
    private(set) var isArmed = false
    /// Finger im sichtbaren Bereich.
    private(set) var finger: CGPoint = .zero
    /// Wo im Widget der Finger angefasst hat, damit es nicht zum Finger springt.
    private(set) var grab: CGSize = .zero
    /// Größe des Platzes, auf dem das Widget gerade landen würde (kleine Widgets ändern sie je nach Reihe).
    private(set) var liftedSize: CGSize = .zero

    /// Lage des Seiteninhalts im sichtbaren Bereich. Ändert sich bei jedem Scroll-Schritt.
    @ObservationIgnored var contentOrigin: CGPoint = .zero
    @ObservationIgnored var viewportHeight: CGFloat = 0
    @ObservationIgnored private var frames: [DashboardWidget: CGRect] = [:]
    @ObservationIgnored private var order: [DashboardWidget] = []
    @ObservationIgnored private var started = false
    @ObservationIgnored private var lastTarget: DashboardWidget?
    @ObservationIgnored private var calmUntil = Date.distantPast
    @ObservationIgnored private var commit: (([DashboardWidget]) -> Void)?
    @ObservationIgnored private var scroll: ((String, UnitPoint) -> Void)?
    @ObservationIgnored private var autoScroll: Task<Void, Never>?

    func setFrame(_ frame: CGRect, for widget: DashboardWidget) {
        frames[widget] = frame
        if widget == dragging, frame.size != liftedSize {
            liftedSize = frame.size
        }
    }

    /// Lange genug gehalten.
    func arm() {
        guard !isArmed else { return }
        isArmed = true
        Haptics.medium()
    }

    /// Finger bewegt (im sichtbaren Bereich). Beim ersten Mal wird das Widget unter dem Startpunkt angehoben.
    /// `commit` speichert die neue Reihenfolge, `scroll` scrollt zu einer ID.
    func update(location: CGPoint, start: CGPoint, order current: [DashboardWidget],
                commit: @escaping ([DashboardWidget]) -> Void, scroll: @escaping (String, UnitPoint) -> Void) {
        finger = location
        if !started {
            started = true
            let point = contentPoint(start)
            guard let hit = current.first(where: { frames[$0]?.contains(point) == true }),
                  let frame = frames[hit] else { return }
            order = current
            self.commit = commit
            self.scroll = scroll
            grab = CGSize(width: point.x - frame.minX, height: point.y - frame.minY)
            liftedSize = frame.size
            lastTarget = nil
            dragging = hit
            startAutoScroll()
        }
        retarget()
    }

    /// Finger losgelassen oder Geste abgebrochen. Mehrfach aufrufen schadet nicht.
    func finish() {
        guard isArmed || started else { return }
        autoScroll?.cancel()
        autoScroll = nil
        let wasDragging = dragging != nil
        withAnimation(.snappy) { dragging = nil }
        isArmed = false
        started = false
        lastTarget = nil
        commit = nil
        scroll = nil
        order = []
        if wasDragging { Haptics.tap() }
    }

    private func contentPoint(_ point: CGPoint) -> CGPoint {
        CGPoint(x: point.x - contentOrigin.x, y: point.y - contentOrigin.y)
    }

    /// Ist der Finger über einem anderen Widget, rückt das gezogene an dessen Stelle. Nur beim Hineinfahren und mit
    /// kurzer Ruhepause danach, damit es nicht hin- und herspringt, während die anderen noch ausweichen.
    private func retarget() {
        guard let dragging, Date.now >= calmUntil else { return }
        let point = contentPoint(finger)
        let target = order.first { $0 != dragging && frames[$0]?.contains(point) == true }
        guard target != lastTarget else { return }
        lastTarget = target
        guard let target, let from = order.firstIndex(of: dragging), let to = order.firstIndex(of: target) else { return }
        var list = order
        list.remove(at: from)
        // Nach dem Entfernen landet es so hinter dem Ziel, wenn es von vorn kam, sonst davor.
        list.insert(dragging, at: to)
        order = list
        calmUntil = Date.now.addingTimeInterval(0.25)
        Haptics.tap()
        commit?(list)
    }

    /// Solange gezogen wird: Ist der Finger nah am oberen oder unteren Rand, Schritt für Schritt weiterscrollen.
    private func startAutoScroll() {
        autoScroll?.cancel()
        autoScroll = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, self.dragging != nil else { return }
                if let step = self.edgeStep() {
                    self.scroll?(step.id, step.anchor)
                    try? await Task.sleep(for: .milliseconds(380))
                    // Der Inhalt ist unter dem Finger weitergerutscht, auch ohne dass er sich bewegt hat.
                    self.retarget()
                } else {
                    try? await Task.sleep(for: .milliseconds(100))
                }
            }
        }
    }

    /// Nächstes Widget, das am Rand nur halb oder gar nicht zu sehen ist.
    private func edgeStep() -> (id: String, anchor: UnitPoint)? {
        let edge: CGFloat = 80
        guard viewportHeight > edge * 2 else { return nil }
        let top = -contentOrigin.y
        let bottom = top + viewportHeight
        let placed = order.compactMap { widget in frames[widget].map { (widget: widget, frame: $0) } }
        if finger.y > viewportHeight - edge {
            let next = placed.filter { $0.frame.maxY > bottom + 1 }.min { $0.frame.minY < $1.frame.minY }
            return next.map { (id: $0.widget.rawValue, anchor: UnitPoint.bottom) }
        }
        if finger.y < edge {
            if let previous = placed.filter({ $0.frame.minY < top - 1 }).max(by: { $0.frame.maxY < $1.frame.maxY }) {
                return (id: previous.widget.rawValue, anchor: UnitPoint.top)
            }
            return top > 1 ? (id: Self.topID, anchor: UnitPoint.top) : nil
        }
        return nil
    }
}

/// Das gezogene Widget über der Seite, am Finger. Eigene View, damit beim Ziehen nur sie neu gezeichnet wird.
struct LiftedWidget<Content: View>: View {
    let model: WidgetDragModel
    let content: Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(model: WidgetDragModel, @ViewBuilder content: () -> Content) {
        self.model = model
        self.content = content()
    }

    var body: some View {
        content
            .allowsHitTesting(false)
            .frame(width: model.liftedSize.width, height: model.liftedSize.height)
            .scaleEffect(reduceMotion ? 1 : 1.04)
            .shadow(color: .black.opacity(0.35), radius: 18, y: 10)
            .offset(x: model.finger.x - model.grab.width, y: model.finger.y - model.grab.height)
            .accessibilityHidden(true)
            .transition(.opacity)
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
