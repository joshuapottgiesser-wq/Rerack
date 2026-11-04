//
//  StalledLiftsViews.swift
//
//  Stagnierende Lifts (Joshi, 04.11.2026): Karte im Statistik-Tab mit bis zu drei Lifts und der ersten
//  Alternative, Großansicht mit Kurve, Bestwert und allen Alternativen. Regeln in `Logic/StalledLifts.swift`.
//  Ohne stagnierende Lifts erscheint die Karte nicht, wie vorher der Plateau-Hinweis.
//

import SwiftUI
import Charts

/// Karte im Statistik-Tab. Antippen öffnet die Großansicht (`StatDetail.stalls`).
struct StalledLiftsCard: View {
    let lifts: [StalledLift]

    private static let shown = 3

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "chart.line.flattrend.xyaxis")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Color(red: 0.16, green: 0.10, blue: 0))
                    .frame(width: 36, height: 36)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.gold))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(lifts.count == 1
                         ? L("1 Lift stagniert", "1 lift has stalled")
                         : L("\(lifts.count) Lifts stagnieren", "\(lifts.count) lifts have stalled"))
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundStyle(Theme.fg)
                    Text(L("Seit mindestens 6 Wochen kein neues e1RM.", "No new e1RM for at least 6 weeks."))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.goldInk)
                }
            }

            ForEach(lifts.prefix(Self.shown)) { lift in
                VStack(alignment: .leading, spacing: 1) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(Names.show(lift.exercise))
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(Theme.fg)
                            .lineLimit(1)
                        Spacer(minLength: 8)
                        Text(L("\(lift.weeks) Wo.", "\(lift.weeks) wk"))
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Theme.goldInk)
                            .monospacedDigit()
                    }
                    if let alternative = lift.alternatives.first {
                        Text(L("Probier: \(alternative.name)", "Try: \(alternative.name)"))
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Theme.goldInk)
                            .lineLimit(1)
                    }
                }
                .accessibilityElement(children: .combine)
            }

            if lifts.count > Self.shown {
                Text(L("und \(lifts.count - Self.shown) weitere", "and \(lifts.count - Self.shown) more"))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.goldInk)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.goldSoft))
    }
}

/// Ein Lift in der Großansicht: seit wann, Kurve der letzten 12 Wochen mit Bestwert, Alternativen.
struct StalledLiftDetailCard: View {
    let lift: StalledLift

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Names.show(lift.exercise))
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundStyle(Theme.fg)
                Text(L("Seit \(lift.weeks) Wochen kein neuer Bestwert, \(lift.sessionsSinceBest) Einheiten seitdem.",
                       "No new best for \(lift.weeks) weeks, \(lift.sessionsSinceBest) sessions since."))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.muted)
            }

            chart
                .frame(height: 140)
                .accessibilityElement()
                .accessibilityLabel(L("e1RM-Verlauf von \(Names.show(lift.exercise)). Bestwert \(Fmt.kg(lift.best)) kg am \(Fmt.shortDay(lift.bestDate)).",
                                      "e1RM history of \(Names.show(lift.exercise)). Best \(Fmt.kg(lift.best)) kg on \(Fmt.shortDay(lift.bestDate))."))

            Text(L("Bestwert \(Fmt.kg(lift.best)) kg e1RM am \(Fmt.shortDay(lift.bestDate))",
                   "Best \(Fmt.kg(lift.best)) kg e1RM on \(Fmt.shortDay(lift.bestDate))"))
                .font(AppFont.label)
                .foregroundStyle(Theme.muted)

            if !lift.alternatives.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text(L("Alternativen", "Alternatives"))
                        .font(AppFont.label)
                        .foregroundStyle(Theme.muted)
                    ForEach(lift.alternatives, id: \.self) { alternative in
                        HStack(spacing: 10) {
                            Image(systemName: "arrow.triangle.swap")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Theme.data)
                                .accessibilityHidden(true)
                            Text(alternative.name)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Theme.fg)
                            Spacer(minLength: 8)
                            if alternative.known {
                                Text(L("Kennst du schon", "In your history"))
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(Theme.data)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(Theme.data.opacity(0.14)))
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .glassCard(padding: 16)
    }

    private var chart: some View {
        let range = ChartScale.range(lift.points.map(\.value) + [lift.best])
        return Chart {
            RuleMark(y: .value("Bestwert", lift.best))
                .foregroundStyle(Theme.gold)
                .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
            ForEach(lift.points) { point in
                LineMark(x: .value("Datum", point.date), y: .value("e1RM", point.value))
                    .foregroundStyle(Theme.data)
                    .interpolationMethod(.monotone)
                PointMark(x: .value("Datum", point.date), y: .value("e1RM", point.value))
                    .foregroundStyle(Theme.data)
                    .symbolSize(24)
            }
        }
        .chartYScale(domain: range)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) {
                AxisValueLabel(format: Date.FormatStyle().day().month(.abbreviated))
            }
        }
    }
}
