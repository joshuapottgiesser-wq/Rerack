//
//  LiquidGlass.swift
//
//  Glas-Look für Karten und Knöpfe. Ab iOS 26 echtes Liquid Glass, auf iOS 17 und 18
//  ein nachgebautes Glas aus Material, Tönung, Kante und Schatten.
//

import SwiftUI

// Liquid Glass ab iOS 26, sonst das bisherige Material.
// `#if compiler(>=6.2)` sorgt dafür, dass das Projekt auch mit älterem Xcode (ohne iOS-26-SDK) baut.

extension View {
    /// Fallback-Glas für iOS 17/18: Material + leichte Tönung + Kante + Schatten.
    func materialGlass<S: Shape>(_ shape: S) -> some View {
        self
            .background(
                shape
                    .fill(.ultraThinMaterial)
                    .overlay(shape.fill(Theme.glassTint))
            )
            .overlay(shape.stroke(Theme.glassStroke, lineWidth: 1))
            .shadow(color: Theme.cardShadow, radius: 16, x: 0, y: 10)
    }
}

#if compiler(>=6.2)

extension View {
    /// Glas-Hintergrund in der gewünschten Form. `interactive` lässt das Glas auf Berührung reagieren (für Knöpfe).
    @ViewBuilder
    func liquidGlass<S: Shape>(in shape: S, interactive: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            let glass: Glass = interactive ? Glass.regular.interactive() : Glass.regular
            self.glassEffect(glass, in: shape)
        } else {
            self.materialGlass(shape)
        }
    }
}

#else

extension View {
    func liquidGlass<S: Shape>(in shape: S, interactive: Bool = false) -> some View {
        self.materialGlass(shape)
    }

}

#endif
