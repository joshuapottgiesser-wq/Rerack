//
//  Theme.swift
//
//  Design-Grundlagen an einer Stelle: Farben (je ein Wert für Hell und Dunkel), Schriften,
//  Zahlen- und Datumsformate in der App-Sprache sowie Haptik (Vibration).
//

import SwiftUI
import UIKit

// MARK: - Farben (Light / Dark)

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}

extension Color {
    /// Farbe, die sich automatisch an Light und Dark Mode anpasst.
    static func adaptive(_ light: UIColor, _ dark: UIColor) -> Color {
        Color(uiColor: UIColor { traits in traits.userInterfaceStyle == .dark ? dark : light })
    }
}

enum Theme {
    // Grundflächen
    static let bg = Color.adaptive(UIColor(hex: 0xF2F3F7), UIColor(hex: 0x0B0D16))
    static let fg = Color.adaptive(UIColor(hex: 0x151826), UIColor(hex: 0xF3F4FA))
    static let muted = Color.adaptive(UIColor(hex: 0x565C70), UIColor(hex: 0xA7ACC2))
    static let track = Color.adaptive(UIColor(hex: 0x151826, alpha: 0.08), UIColor(white: 1, alpha: 0.10))
    static let trackStrong = Color.adaptive(UIColor(hex: 0x151826, alpha: 0.20), UIColor(white: 1, alpha: 0.22))
    static let solid = Color.adaptive(UIColor.white, UIColor(hex: 0x1F2232))
    static let solidEdge = Color.adaptive(UIColor(hex: 0xD7DAE3), UIColor(hex: 0x0A0B12))

    // Glas
    static let glassTint = Color.adaptive(UIColor(white: 1, alpha: 0.55), UIColor(white: 1, alpha: 0.04))
    static let glassStroke = Color.adaptive(UIColor(white: 1, alpha: 0.95), UIColor(white: 1, alpha: 0.12))
    static let cardShadow = Color.adaptive(UIColor(hex: 0x1F2440, alpha: 0.12), UIColor.clear)

    // Ember: Aktion und Streak
    static let ember = Color.adaptive(UIColor(hex: 0xF04E14), UIColor(hex: 0xFF6A2E))
    static let emberDeep = Color.adaptive(UIColor(hex: 0xB53A0C), UIColor(hex: 0x9E330B))
    static let emberSoft = Color.adaptive(UIColor(hex: 0xF04E14, alpha: 0.12), UIColor(hex: 0xFF6A2E, alpha: 0.18))

    // Gold: Rekorde
    static let gold = Color.adaptive(UIColor(hex: 0xFFB020), UIColor(hex: 0xFFC247))
    static let goldSoft = Color.adaptive(UIColor(hex: 0xFFB020, alpha: 0.20), UIColor(hex: 0xFFC247, alpha: 0.14))
    static let goldInk = Color.adaptive(UIColor(hex: 0x6E4300), UIColor(hex: 0xFFD27A))

    // Violett: XP und Level
    static let violet = Color.adaptive(UIColor(hex: 0x6A52F0), UIColor(hex: 0x9C88FF))
    static let violetSoft = Color.adaptive(UIColor(hex: 0x6A52F0, alpha: 0.12), UIColor(hex: 0x9C88FF, alpha: 0.18))

    // Teal: Daten und Fortschritt
    static let teal = Color.adaptive(UIColor(hex: 0x0F9E8D), UIColor(hex: 0x2FD3BF))
    static let tealSoft = Color.adaptive(UIColor(hex: 0x0F9E8D, alpha: 0.14), UIColor(hex: 0x2FD3BF, alpha: 0.16))

    // Status
    static let good = Color.adaptive(UIColor(hex: 0x16884C), UIColor(hex: 0x4CD08A))
    static let goodSoft = Color.adaptive(UIColor(hex: 0x16884C, alpha: 0.12), UIColor(hex: 0x4CD08A, alpha: 0.16))

    // Farblicht im Hintergrund
    static let glowEmber = Color.adaptive(UIColor(hex: 0xFF5A1F, alpha: 0.26), UIColor(hex: 0xFF6A2E, alpha: 0.42))
    static let glowViolet = Color.adaptive(UIColor(hex: 0x7C62FF, alpha: 0.24), UIColor(hex: 0x7C62FF, alpha: 0.40))
    static let glowTeal = Color.adaptive(UIColor(hex: 0x14B8A6, alpha: 0.22), UIColor(hex: 0x2FD3BF, alpha: 0.26))
}

// MARK: - Schrift

enum AppFont {
    /// Große, schmale Zahlen (Ember-Stil).
    static func number(_ size: CGFloat) -> Font {
        .system(size: size, weight: .heavy).width(.condensed)
    }

    static func title(_ size: CGFloat) -> Font {
        .system(size: size, weight: .heavy)
    }

    static let label = Font.system(size: 12, weight: .semibold)
}

// MARK: - Formatierung (deutsch)

enum Fmt {
    static func kg(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...1)).locale(AppLanguage.locale))
    }

    static func tons(_ kilos: Double) -> String {
        (kilos / 1000).formatted(.number.precision(.fractionLength(1)).locale(AppLanguage.locale)) + " t"
    }

    static func int(_ value: Int) -> String {
        value.formatted(.number.locale(AppLanguage.locale))
    }

    static func decimal(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1)).locale(AppLanguage.locale))
    }

    static func duration(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(seconds))
        if s >= 3600 {
            return String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60)
        }
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    static func percent(_ fraction: Double) -> String {
        (fraction * 100).formatted(.number.precision(.fractionLength(0)).locale(AppLanguage.locale)) + " %"
    }

    /// z. B. „Samstag, 24. Oktober“ / „Saturday, October 24“
    static func longDay(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(AppLanguage.locale))
    }

    /// z. B. „Sa., 24. Okt.“
    static func shortDay(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(AppLanguage.locale))
    }

    static func weekday(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide).locale(AppLanguage.locale))
    }

    static func time(_ date: Date) -> String {
        date.formatted(.dateTime.hour().minute().locale(AppLanguage.locale))
    }
}

// MARK: - Haptik

// MARK: - Bewegung

/// Kurven und Dauern nach Emil Kowalskis Animations-Regeln (Skill `animate`, eingeführt 29.10.2026).
/// Neue Animationen nehmen ihre Werte von hier, statt eigene Kurven zu erfinden.
enum Motion {
    /// Kräftiges Ease-out für Ein- und Ausblenden, entspricht cubic-bezier(0.23, 1, 0.32, 1).
    /// UI-Animationen bleiben unter 300 ms.
    static func easeOut(_ duration: Double) -> Animation {
        .timingCurve(0.23, 1, 0.32, 1, duration: duration)
    }

    /// Feder für Elemente, die lebendig wirken sollen (Apple-Stil, wenig Nachschwingen).
    static let alive: Animation = .spring(duration: 0.5, bounce: 0.2)

    /// Abstand beim Nacheinander-Erscheinen. Laut Regel 30–80 ms, nie alles auf einmal.
    static let stagger: Double = 0.08
}

enum Haptics {
    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func medium() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}
