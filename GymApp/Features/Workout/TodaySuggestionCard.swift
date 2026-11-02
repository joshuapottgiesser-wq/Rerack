//
//  TodaySuggestionCard.swift
//
//  Ruhige Zeile mit der Vorlage des Tages (`WeeklyPlan`), im Heute-Tab und in „Training starten“.
//  Bewusst nur ein Vorschlag: kleiner Knopf, der Hauptbutton und alle anderen Wege bleiben gleich.
//

import SwiftUI

struct TodaySuggestionCard: View {
    let template: WorkoutTemplate
    var onStart: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(L("Heute vorgeschlagen", "Suggested today"))
                    .font(AppFont.label)
                    .foregroundStyle(Theme.muted)
                Text(Names.show(template.name))
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundStyle(Theme.fg)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(template.exerciseNames.count == 1 ? L("1 Übung", "1 exercise") : L("\(template.exerciseNames.count) Übungen", "\(template.exerciseNames.count) exercises"))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 8)
            Button {
                Haptics.tap()
                onStart()
            } label: {
                Text(L("Starten", "Start"))
                    .font(.system(size: 14, weight: .bold))
                    .frame(minHeight: 44)
                    .padding(.horizontal, 6)
            }
            .buttonStyle(.bordered)
            .tint(Theme.ember)
            .accessibilityLabel(L("\(Names.show(template.name)) starten", "Start \(Names.show(template.name))"))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 22, padding: 14)
    }
}
