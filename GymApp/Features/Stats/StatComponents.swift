//
//  StatComponents.swift
//
//  Bausteine, die Heute-Tab, Statistik-Tab und Großansicht teilen: Antippen zum Vergrößern
//  (`statExpandable`, ab iOS 18 mit Zoom aus der Kachel), Trainingskalender und Muskelbalance.
//

import SwiftUI
import Charts

/// Was die Großansicht (`StatDetailView`) zeigen kann.
enum StatDetail: Hashable {
    case week, streak, records, volume, sets, calendar, muscles, volumeStrength
    /// Stagnierende Lifts mit Alternativen (`StalledLiftsViews.swift`).
    case stalls
    /// Übung der Kraftkurve. `nil` = häufigste Übung.
    case strength(String?)

    var id: String {
        switch self {
        case .week: return "week"
        case .streak: return "streak"
        case .records: return "records"
        case .volume: return "volume"
        case .sets: return "sets"
        case .calendar: return "calendar"
        case .muscles: return "muscles"
        case .volumeStrength: return "volumeStrength"
        case .stalls: return "stalls"
        case .strength: return "strength"
        }
    }

    var title: String {
        switch self {
        case .week: return L("Trainings pro Woche", "Workouts per week")
        case .streak: return L("Streak", "Streak")
        case .records: return L("Rekorde", "Records")
        case .volume: return L("Volumen", "Volume")
        case .sets: return L("Sätze pro Woche", "Sets per week")
        case .calendar: return L("Trainingskalender", "Training calendar")
        case .muscles: return L("Muskelbalance", "Muscle balance")
        case .volumeStrength: return L("Volumen und Kraft", "Volume and strength")
        case .stalls: return L("Stagnierende Lifts", "Stalled lifts")
        case .strength: return L("Kraftkurve", "Strength curve")
        }
    }
}

/// Eine geöffnete Großansicht. `sourceID` sagt, aus welcher Kachel sie heranzoomt, denn dieselbe
/// Statistik kann im Heute-Tab zweimal vorkommen (z. B. Volumen als Quadrat und als breite Karte).
struct StatPresentation: Identifiable {
    let stat: StatDetail
    let sourceID: String

    var id: String { sourceID }
}

extension View {
    /// Macht eine Kachel antippbar, ohne eigenes Symbol (Joshi, 03.11.2026: einfach draufklicken).
    /// VoiceOver bekommt die Aktion „vergrößern“. Knöpfe in der Kachel behalten ihren Vorrang.
    func statExpandable(_ stat: StatDetail, source: String? = nil, in namespace: Namespace.ID, selection: Binding<StatPresentation?>) -> some View {
        modifier(StatExpandable(stat: stat, sourceID: source ?? stat.id, namespace: namespace, selection: selection))
    }

    /// Gegenstück zu `statExpandable` auf dem Inhalt des Sheets.
    func statZoomDestination(sourceID: String, in namespace: Namespace.ID) -> some View {
        modifier(StatZoomDestination(sourceID: sourceID, namespace: namespace))
    }
}

private struct StatExpandable: ViewModifier {
    let stat: StatDetail
    let sourceID: String
    let namespace: Namespace.ID
    @Binding var selection: StatPresentation?

    func body(content: Content) -> some View {
        let tappable = content
            .contentShape(Rectangle())
            .onTapGesture { open() }
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(named: L("\(stat.title) vergrößern", "Enlarge \(stat.title)")) { open() }

        if #available(iOS 18.0, *) {
            tappable.matchedTransitionSource(id: sourceID, in: namespace)
        } else {
            tappable
        }
    }

    private func open() {
        Haptics.tap()
        selection = StatPresentation(stat: stat, sourceID: sourceID)
    }
}

private struct StatZoomDestination: ViewModifier {
    let sourceID: String
    let namespace: Namespace.ID
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else if #available(iOS 18.0, *) {
            content.navigationTransition(.zoom(sourceID: sourceID, in: namespace))
        } else {
            content
        }
    }
}

// MARK: - Y-Achse

/// Y-Achse für Verläufe (Joshi, 03.11.2026): nicht ab null, sondern eng um die eigenen Werte, damit Fortschritt
/// sichtbar wird. Nur für Linien. Balken starten weiter bei null, sonst wirken kleine Unterschiede riesig.
/// Wochen ohne Training (0) zählen nicht für den Bereich und liegen am unteren Rand.
enum ChartScale {
    static func range(_ values: [Double]) -> ClosedRange<Double> {
        let data = values.filter { $0 > 0 }
        guard let low = data.min(), let high = data.max() else { return 0...1 }
        let pad = high > low ? (high - low) * 0.15 : max(high * 0.05, 0.5)
        return max(0, low - pad)...(high + pad)
    }

    /// Wert, der unter dem Bereich liegt (Woche ohne Training), auf den unteren Rand setzen.
    static func lift(_ value: Double, in range: ClosedRange<Double>) -> Double {
        max(value, range.lowerBound)
    }
}

// MARK: - Sätze pro Woche in der Kraftkurve

/// Sätze einer Übung pro Woche als Balken hinter der Kraftkurve (Joshi, 08.11.2026). Ein Schalter in der
/// Großansicht „Kraft“ (`showKey`) blendet sie überall ein, wo die Kraftkurve steht: Großansicht, Statistik-Tab
/// und Heute. Swift Charts kennt nur eine Y-Skala, deshalb werden die Balken auf den Bereich der e1RM-Achse
/// umgerechnet. Wo es eine Achse gibt, steht rechts eine eigene Beschriftung mit den echten Satzzahlen.
struct WeeklySetsOverlay {
    static let showKey = "strengthShowSets"
    static let opacity = 0.24

    let points: [WeekValue]
    /// Oberes Ende der rechten Achse: doppelter glatter Wert (1, 2, 5 × 10ⁿ), damit auch die Mitte ganzzahlig ist.
    let top: Double
    /// Wochen im Zeitraum, für die Balkenbreite.
    let weeks: Int

    /// `nil`, wenn es im Zeitraum keine Sätze gibt.
    init?(points: [WeekValue], weeks: Int) {
        guard let highest = points.map(\.value).max(), highest > 0 else { return nil }
        self.points = points
        self.weeks = max(weeks, 1)
        top = 2 * Self.nice(highest * 1.05 / 2)
    }

    func value(at week: Date) -> Double {
        points.first { $0.weekStart == week }?.value ?? 0
    }

    /// Satzzahl auf die e1RM-Achse umgerechnet: 0 am unteren Rand, `top` am oberen.
    func position(_ sets: Double, in range: ClosedRange<Double>) -> Double {
        range.lowerBound + sets / top * (range.upperBound - range.lowerBound)
    }

    /// Umkehrung von `position`, für die Beschriftung rechts.
    func sets(at position: Double, in range: ClosedRange<Double>) -> Double {
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return 0 }
        return (position - range.lowerBound) / span * top
    }

    /// Positionen der Striche rechts: 0, Mitte, oben.
    func ticks(in range: ClosedRange<Double>) -> [Double] {
        [0, 0.5, 1].map { position($0 * top, in: range) }
    }

    /// Schmal bei vielen Wochen, höchstens 14 pt.
    var barWidth: CGFloat {
        CGFloat(max(2, min(14, 180 / Double(weeks))))
    }

    static func text(_ sets: Double) -> String {
        let count = Int(sets.rounded())
        return count == 1 ? L("1 Satz", "1 set") : L("\(count) Sätze", "\(count) sets")
    }

    private static func nice(_ value: Double) -> Double {
        guard value > 1 else { return 1 }
        let magnitude = pow(10, floor(log10(value)))
        for step in [1.0, 2, 5] where step * magnitude >= value {
            return step * magnitude
        }
        return 10 * magnitude
    }
}

/// Die Balken selbst, zum Einsetzen in ein Kraftkurven-Diagramm vor der Linie.
struct WeeklySetsBars: ChartContent {
    let overlay: WeeklySetsOverlay
    let range: ClosedRange<Double>

    var body: some ChartContent {
        ForEach(overlay.points) { point in
            BarMark(x: .value("Woche", point.weekStart),
                    yStart: .value("Sätze", range.lowerBound),
                    yEnd: .value("Sätze", overlay.position(point.value, in: range)),
                    width: .fixed(overlay.barWidth))
                .foregroundStyle(Theme.data.opacity(WeeklySetsOverlay.opacity))
                .cornerRadius(2)
                // Die Höhe ist umgerechnet, VoiceOver soll die echte Zahl vorlesen.
                .accessibilityLabel(L("Sätze", "Sets"))
                .accessibilityValue(WeeklySetsOverlay.text(point.value))
        }
    }
}

/// Legende: Linie = e1RM (links), Balken = Sätze pro Woche (rechts). Form statt nur Farbe.
struct WeeklySetsLegend: View {
    var body: some View {
        HStack(spacing: 16) {
            HStack(spacing: 6) {
                Capsule().fill(Theme.data).frame(width: 16, height: 3)
                Text(L("e1RM, links", "e1RM, left"))
            }
            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(Theme.data.opacity(WeeklySetsOverlay.opacity))
                    .frame(width: 10, height: 12)
                Text(L("Sätze pro Woche, rechts", "Sets per week, right"))
            }
        }
        .font(AppFont.label)
        .foregroundStyle(Theme.muted)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Trainingskalender

/// Farben des Trainingskalenders: kein Training, dann drei Volumen-Stufen.
enum HeatmapStyle {
    static var colors: [Color] {
        [Theme.track, Theme.ember.opacity(0.32), Theme.ember.opacity(0.62), Theme.ember]
    }
}

struct HeatmapLegend: View {
    var body: some View {
        HStack(spacing: 4) {
            Text(L("weniger", "less"))
            ForEach(0..<4, id: \.self) { i in
                RoundedRectangle(cornerRadius: 3).fill(HeatmapStyle.colors[i]).frame(width: 12, height: 12)
            }
            Text(L("mehr", "more"))
        }
        .font(.system(size: 11, weight: .semibold))
        .foregroundStyle(Theme.muted)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .accessibilityHidden(true)
    }
}

/// Kalender der letzten 12 Wochen, ohne Karte. Im Statistik-Tab steht er direkt auf dem Hintergrund.
struct TrainingHeatmap: View {
    let engine: ProgressEngine

    var body: some View {
        let levels = engine.dayLevels(weeks: 12)
        let trainedDays = levels.flatMap { $0 }.filter { $0 > 0 }.count

        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: L("Trainingstage · 12 Wochen", "Training days · 12 weeks"), detail: L("\(trainedDays) Tage", "\(trainedDays) days"))
            HStack(spacing: 4) {
                ForEach(0..<levels.count, id: \.self) { week in
                    VStack(spacing: 4) {
                        ForEach(0..<7, id: \.self) { day in
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(HeatmapStyle.colors[min(levels[week][day], 3)])
                                .frame(height: 18)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .accessibilityElement()
            .accessibilityLabel(L("Trainingskalender: \(trainedDays) Trainingstage in 12 Wochen", "Training calendar: \(trainedDays) training days in 12 weeks"))
            HeatmapLegend()
        }
    }
}

// MARK: - Muskelbalance

/// Arbeitssätze pro Muskelgruppe gegen einen Zielbereich, gestaffelt nach Größe der Muskelgruppe
/// (Joshi, 04.11.2026, statt eines Ziels von 10 für alle): Rücken und Beine am höchsten, dann Brust,
/// dann Arme, dann Schultern und Core. Gezählt werden nur direkte Sätze (eine Muskelgruppe pro Übung),
/// Schultern, Arme und Core bekommen über die Grundübungen zusätzlich viel indirekt mit.
/// Quellen und Grenzen: `docs/ENTSCHEIDUNGEN.md` → Muskelbalance.
struct MuscleBalanceList: View {
    struct Tier {
        let muscles: [String]
        let range: ClosedRange<Int>
    }

    /// Stufen von oben nach unten, so werden die Zeilen auch angezeigt.
    static let tiers: [Tier] = [
        Tier(muscles: ["Rücken", "Beine"], range: 12...18),
        Tier(muscles: ["Brust"], range: 10...16),
        Tier(muscles: ["Arme"], range: 8...14),
        Tier(muscles: ["Schultern", "Rumpf"], range: 6...12)
    ]

    /// Zielbereich einer Muskelgruppe. Unbekannte Gruppen bekommen den untersten Bereich.
    static func range(for muscle: String) -> ClosedRange<Int> {
        tiers.first { $0.muscles.contains(muscle) }?.range ?? tiers[tiers.count - 1].range
    }

    let sets: [String: Int]

    var body: some View {
        let topMax = Self.tiers.map(\.range.upperBound).max() ?? 18
        let maxScale = Double(max(topMax + 2, sets.values.max() ?? 0))

        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(Self.tiers.enumerated()), id: \.offset) { index, tier in
                if index > 0 {
                    Rectangle()
                        .fill(Theme.track)
                        .frame(height: 1)
                        .accessibilityHidden(true)
                }
                ForEach(tier.muscles, id: \.self) { muscle in
                    row(muscle: muscle, range: tier.range, maxScale: maxScale)
                }
            }
        }
    }

    private func row(muscle: String, range: ClosedRange<Int>, maxScale: Double) -> some View {
        let count = sets[muscle] ?? 0
        let status = Self.status(count, range: range)
        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(Names.show(muscle))
                    .font(.system(size: 14, weight: .semibold))
                Text("\(range.lowerBound)–\(range.upperBound)")
                    .font(.system(size: 11, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Theme.muted)
            }
            .frame(width: 78, alignment: .leading)
            GeometryReader { geo in
                let x = { (value: Int) in geo.size.width * Double(value) / maxScale }
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.track)
                    // Zielbereich als helles Band auf der Spur.
                    Rectangle()
                        .fill(Theme.goodSoft)
                        .frame(width: max(0, x(range.upperBound) - x(range.lowerBound)))
                        .offset(x: x(range.lowerBound))
                    Capsule()
                        .fill(status.color)
                        .frame(width: max(0, x(count)))
                    ForEach([range.lowerBound, range.upperBound], id: \.self) { bound in
                        Rectangle()
                            .fill(Theme.fg)
                            .frame(width: 2, height: 18)
                            .offset(x: x(bound) - 1)
                    }
                }
            }
            .frame(height: 10)
            Text("\(count)")
                .font(.system(size: 14, weight: .heavy))
                .monospacedDigit()
                .frame(width: 26, alignment: .trailing)
            Text(status.label)
                .font(.system(size: 11, weight: .heavy))
                .foregroundStyle(status.ink)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(status.soft))
                .frame(width: 76, alignment: .trailing)
        }
        .foregroundStyle(Theme.fg)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("\(Names.show(muscle)): \(count) Arbeitssätze, Ziel \(range.lowerBound) bis \(range.upperBound), \(status.label)",
                              "\(Names.show(muscle)): \(count) working sets, goal \(range.lowerBound) to \(range.upperBound), \(status.label)"))
    }

    /// Über dem Bereich ist kein Fehler (mehr Sätze bringen laut Pelland 2024 weiter etwas, nur weniger),
    /// deshalb neutral statt Warnfarbe.
    private static func status(_ count: Int, range: ClosedRange<Int>) -> (label: String, color: Color, soft: Color, ink: Color) {
        if count > range.upperBound { return (L("darüber", "above"), Theme.data, Theme.track, Theme.fg) }
        if count >= range.lowerBound { return (L("im Ziel", "on target"), Theme.data, Theme.goodSoft, Theme.good) }
        if count >= range.lowerBound - 2 { return (L("knapp", "close"), Theme.data, Theme.track, Theme.fg) }
        return (L("zu wenig", "too little"), Theme.gold, Theme.goldSoft, Theme.goldInk)
    }
}
