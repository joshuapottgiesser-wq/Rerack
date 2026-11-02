//
//  PlateCalculator.swift
//
//  Rechnet aus, welche Scheiben pro Seite auf die Langhantel gehören. Immer die größte Scheibe, die noch passt.
//

import Foundation

enum PlateCalculator {
    static let barWeight = 20.0
    static let plates: [Double] = [25, 20, 15, 10, 5, 2.5, 1.25]

    struct Load: Equatable {
        /// Scheiben pro Seite, schwerste zuerst. Leer = nur die Stange.
        let perSide: [Double]
        /// Was sich mit den Scheiben nicht legen lässt, pro Seite (z. B. umgerechnete lbs aus dem Strong-Import).
        let remainder: Double
    }

    /// `nil`, wenn das Gewicht leichter als die Stange ist.
    static func load(total: Double) -> Load? {
        guard total >= barWeight else { return nil }
        var left = (total - barWeight) / 2
        var perSide: [Double] = []
        for plate in plates {
            while left >= plate - 0.001 {
                perSide.append(plate)
                left -= plate
            }
        }
        return Load(perSide: perSide, remainder: left > 0.001 ? left : 0)
    }
}
