//
//  StatComponents.swift
//
//  Bausteine, die Heute-Tab, Statistik-Tab und Großansicht teilen: Antippen zum Vergrößern
//  (`statExpandable`, ab iOS 18 mit Zoom aus der Kachel), Trainingskalender und Muskelbalance.
//

import SwiftUI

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

/// Arbeitssätze pro Muskelgruppe gegen das Ziel, eine Zeile pro Muskel.
struct MuscleBalanceList: View {
    static let target = 10

    let sets: [String: Int]

    var body: some View {
        let maxScale = Double(max(16, sets.values.max() ?? 0))

        ForEach(SeedData.muscles, id: \.self) { muscle in
            let count = sets[muscle] ?? 0
            let status = Self.status(count)
            HStack(spacing: 8) {
                Text(Names.show(muscle))
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 78, alignment: .leading)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.track)
                        Capsule()
                            .fill(status.color)
                            .frame(width: max(0, geo.size.width * Double(count) / maxScale))
                        Rectangle()
                            .fill(Theme.fg)
                            .frame(width: 2, height: 18)
                            .offset(x: geo.size.width * Double(Self.target) / maxScale - 1)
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
            .accessibilityElement(children: .combine)
        }
    }

    private static func status(_ count: Int) -> (label: String, color: Color, soft: Color, ink: Color) {
        if count >= target { return (L("im Ziel", "on target"), Theme.data, Theme.goodSoft, Theme.good) }
        if count >= target - 2 { return (L("knapp", "close"), Theme.data, Theme.track, Theme.fg) }
        return (L("zu wenig", "too little"), Theme.gold, Theme.goldSoft, Theme.goldInk)
    }
}
