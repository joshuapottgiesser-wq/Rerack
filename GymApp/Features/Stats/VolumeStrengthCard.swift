//
//  VolumeStrengthCard.swift
//
//  Statistik-Karte „Volumen und Kraft“ (Joshi, 02.11.2026): pro Muskelgruppe Ø Arbeitssätze pro Woche
//  gegen die Kraftveränderung der letzten 8 abgeschlossenen Wochen, darunter die Zahlen als Liste und
//  höchstens zwei Coach-Hinweise. Die Statistik ist kostenlos, die Hinweise gehören zum Coach (Pro).
//  Logik und Quellen: `Logic/VolumeStrength.swift`.
//

import Charts
import SwiftUI

struct VolumeStrengthCard: View {
    let rows: [MuscleVolumeStrength]
    /// Zeitraum der Zeilen in Wochen (folgt dem Zeitraum-Schalter, mindestens 12).
    let weeks: Int
    /// Grundlage der Coach-Hinweise: immer die letzten 12 Wochen, damit „Alle“ alte Trainings nicht mitzählt.
    let hintRows: [MuscleVolumeStrength]
    var onLocked: () -> Void
    /// Höher in der Großansicht (`StatDetailView`).
    var chartHeight: CGFloat = 180

    private var charted: [MuscleVolumeStrength] { rows.filter { $0.strengthChange != nil } }
    private var hints: [VolumeHint] { VolumeStrength.hints(hintRows) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: L("Volumen und Kraft", "Volume and strength"),
                         detail: L("\(weeks) Wochen", "\(weeks) weeks"))

            if charted.isEmpty {
                Text(L("Nach ein paar Wochen mit Gewicht siehst du hier, wie deine Sätze pro Woche und dein Kraftzuwachs zusammenhängen.",
                       "After a few weeks with weights you will see how your weekly sets relate to your strength gains."))
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                chart
            }

            VStack(spacing: 8) {
                ForEach(rows) { row in
                    rowView(row)
                }
            }

            if !hints.isEmpty {
                coachSection
            }
        }
        .glassCard(padding: 14)
    }

    // MARK: Diagramm

    private var chart: some View {
        Chart {
            RuleMark(y: .value(L("Kraft", "Strength"), 0.0))
                .foregroundStyle(Theme.track)
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            ForEach(charted) { row in
                PointMark(x: .value(L("Sätze pro Woche", "Sets per week"), row.setsPerWeek),
                          y: .value(L("Kraft", "Strength"), (row.strengthChange ?? 0) * 100))
                    .foregroundStyle(color(row.strengthChange))
                    .symbolSize(90)
                    .annotation(position: .top, spacing: 4) {
                        Text(Names.show(row.muscle))
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Theme.muted)
                    }
            }
        }
        .chartXAxisLabel(L("Ø Sätze pro Woche", "Avg. sets per week"), alignment: .center)
        .chartYAxisLabel(L("Kraft %", "Strength %"))
        .chartXScale(domain: 0...xMax)
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { _ in
                AxisGridLine().foregroundStyle(Theme.track)
                AxisValueLabel().foregroundStyle(Theme.muted)
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                AxisValueLabel().foregroundStyle(Theme.muted)
            }
        }
        .frame(height: chartHeight)
        .accessibilityElement()
        .accessibilityLabel(L("Diagramm Sätze pro Woche gegen Kraftveränderung je Muskelgruppe. Die Werte stehen in der Liste darunter.",
                              "Chart of weekly sets against strength change per muscle group. The values are in the list below."))
    }

    private var xMax: Double {
        max(12, (charted.map(\.setsPerWeek).max() ?? 0) * 1.15)
    }

    // MARK: Liste

    private func rowView(_ row: MuscleVolumeStrength) -> some View {
        HStack(spacing: 8) {
            Text(Names.show(row.muscle))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.fg)
                .frame(width: 78, alignment: .leading)
            Text(L("Ø \(Fmt.decimal(row.setsPerWeek)) Sätze · \(Fmt.decimal(row.daysPerWeek))× pro Woche",
                   "avg. \(Fmt.decimal(row.setsPerWeek)) sets · \(Fmt.decimal(row.daysPerWeek))× a week"))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 4)
            Text(changeText(row.strengthChange))
                .font(.system(size: 13, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(row.strengthChange == nil ? Theme.muted : color(row.strengthChange))
        }
        .accessibilityElement(children: .combine)
    }

    private func changeText(_ change: Double?) -> String {
        guard let change else { return "–" }
        let percent = (change * 100 * 10).rounded() / 10
        if percent > 0 { return "+" + Fmt.decimal(percent) + " %" }
        if percent < 0 { return "−" + Fmt.decimal(abs(percent)) + " %" }
        return "± 0 %"
    }

    private func color(_ change: Double?) -> Color {
        guard let change else { return Theme.muted }
        return change >= VolumeStrength.stagnation ? Theme.good : Theme.goldInk
    }

    // MARK: Coach

    @ViewBuilder
    private var coachSection: some View {
        if ProStore.shared.isUnlocked(.coach) {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(hints) { hint in
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: hint.kind == .moreSets ? "plus.circle.fill" : "calendar.badge.plus")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(Theme.violet)
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(Theme.violetSoft))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L("Coach", "Coach"))
                                .font(AppFont.label)
                                .foregroundStyle(Theme.violet)
                            Text(hint.text)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Theme.fg)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        } else {
            Button(action: onLocked) {
                HStack(spacing: 10) {
                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Theme.violet)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(Theme.violetSoft))
                        .accessibilityHidden(true)
                    Text(L("Der Coach hat \(hints.count == 1 ? "einen Hinweis" : "\(hints.count) Hinweise") zu deinem Volumen.",
                           "The coach has \(hints.count == 1 ? "a tip" : "\(hints.count) tips") on your volume."))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.fg)
                    Spacer(minLength: 4)
                    Image(systemName: "lock.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Theme.muted)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}
