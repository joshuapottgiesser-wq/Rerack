//
//  PlateRow.swift
//
//  Scheiben-Rechner im Lift-Fenster: zeigt eine Seite der Langhantel in den üblichen Scheibenfarben
//  und darunter die Scheiben als Text. Ändert sich mit jedem Tippen auf − / +.
//

import SwiftUI

struct PlateRow: View {
    let load: PlateCalculator.Load

    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 2) {
                Capsule().fill(Theme.trackStrong).frame(width: 14, height: 6)
                ForEach(Array(load.perSide.enumerated()), id: \.offset) { _, plate in
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(Theme.plate(plate))
                        .frame(width: plate >= 10 ? 8 : 5, height: Self.height(plate))
                }
                Capsule().fill(Theme.trackStrong).frame(width: 10, height: 6)
            }
            .frame(height: 44)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text(summary)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.fg)
                    .monospacedDigit()
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                Text(L("pro Seite, Stange \(Fmt.kg(PlateCalculator.barWeight)) kg", "per side, \(Fmt.kg(PlateCalculator.barWeight)) kg bar"))
                    .font(AppFont.label)
                    .foregroundStyle(Theme.muted)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private var summary: String {
        guard !load.perSide.isEmpty else {
            return load.remainder > 0 ? "≈ " + L("Nur die Stange", "Bar only") : L("Nur die Stange", "Bar only")
        }
        let plates = load.perSide.map { Fmt.kg($0) }.joined(separator: " + ") + " kg"
        return load.remainder > 0 ? "≈ " + plates : plates
    }

    /// Schwere Scheiben sind größer, damit man die Stange auf einen Blick liest.
    private static func height(_ plate: Double) -> CGFloat {
        switch plate {
        case 20...: return 44
        case 15: return 38
        case 10: return 32
        case 5: return 24
        case 2.5: return 18
        default: return 14
        }
    }
}
