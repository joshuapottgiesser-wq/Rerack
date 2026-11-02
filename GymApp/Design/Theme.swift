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

/// Wählbare Farbpalette (Richtung „Aktuell reduziert“, Joshi, 02.11.2026): ein Akzent plus eine Datenfarbe.
/// Alle Text-Kombinationen haben mindestens 4,5:1 Kontrast, auch die Schrift auf dem Akzent (`onAccent`).
enum AppPalette: String, CaseIterable, Identifiable {
    case ember, emberOnly, ice, sage, rose

    static let storageKey = "appPalette"

    /// Wird beim Auflösen jeder Farbe gelesen, deshalb hier zwischengespeichert statt jedes Mal aus UserDefaults.
    static var current = AppPalette(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .ember {
        didSet { UserDefaults.standard.set(current.rawValue, forKey: storageKey) }
    }

    struct Colors {
        let accent: UInt32
        let accentDeep: UInt32
        let onAccent: UInt32
        let data: UInt32
    }

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ember: return "Ember"
        case .emberOnly: return L("Nur Ember", "Ember only")
        case .ice: return L("Eis", "Ice")
        case .sage: return L("Salbei", "Sage")
        case .rose: return "Rosé"
        }
    }

    var dark: Colors {
        switch self {
        case .ember: return Colors(accent: 0xFF6A2E, accentDeep: 0x9E330B, onAccent: 0x1A0A03, data: 0x2FD3BF)
        case .emberOnly: return Colors(accent: 0xFF6A2E, accentDeep: 0x9E330B, onAccent: 0x1A0A03, data: 0xF3F4FA)
        case .ice: return Colors(accent: 0x59C3FF, accentDeep: 0x1E6E9E, onAccent: 0x04121C, data: 0x59C3FF)
        case .sage: return Colors(accent: 0x9BD6A8, accentDeep: 0x4F8A5D, onAccent: 0x0B1A0F, data: 0x9BD6A8)
        case .rose: return Colors(accent: 0xFF8FB3, accentDeep: 0xA84A6C, onAccent: 0x2A0A16, data: 0xFFC2D4)
        }
    }

    var light: Colors {
        switch self {
        case .ember: return Colors(accent: 0xC63C0B, accentDeep: 0x8F2B07, onAccent: 0xFFFFFF, data: 0x0B7F71)
        case .emberOnly: return Colors(accent: 0xC63C0B, accentDeep: 0x8F2B07, onAccent: 0xFFFFFF, data: 0x151826)
        case .ice: return Colors(accent: 0x1270AB, accentDeep: 0x0D527D, onAccent: 0xFFFFFF, data: 0x1270AB)
        case .sage: return Colors(accent: 0x2F7A45, accentDeep: 0x1E5230, onAccent: 0xFFFFFF, data: 0x2F7A45)
        case .rose: return Colors(accent: 0xC23D6E, accentDeep: 0x8A2449, onAccent: 0xFFFFFF, data: 0xC23D6E)
        }
    }

    /// XP nutzen die Datenfarbe, damit es bei zwei Farben pro AppPalette bleibt. „Nur Ember“ hat als Datenfarbe
    /// Weiß bzw. Schwarz, dort laufen XP im Akzent.
    fileprivate func xp(_ colors: Colors) -> UInt32 {
        self == .emberOnly ? colors.accent : colors.data
    }
}

extension Color {
    /// Farbe aus der aktuellen AppPalette. Wechselt die AppPalette, baut `RootView` die Tabs neu auf.
    fileprivate static func palette(lightAlpha: CGFloat = 1, darkAlpha: CGFloat = 1, _ pick: @escaping (AppPalette, AppPalette.Colors) -> UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let palette = AppPalette.current
            return traits.userInterfaceStyle == .dark
                ? UIColor(hex: pick(palette, palette.dark), alpha: darkAlpha)
                : UIColor(hex: pick(palette, palette.light), alpha: lightAlpha)
        })
    }
}

enum Theme {
    // Grundflächen. Dunkel: OLED-Schwarz, Karten mit 6 % Weiß (deckend gerechnet, spart Grafikarbeit).
    static let bg = Color.adaptive(UIColor(hex: 0xF2F3F7), UIColor.black)
    static let fg = Color.adaptive(UIColor(hex: 0x151826), UIColor(hex: 0xF3F4FA))
    static let muted = Color.adaptive(UIColor(hex: 0x565C70), UIColor(hex: 0xA7ACC2))
    static let track = Color.adaptive(UIColor(hex: 0x151826, alpha: 0.08), UIColor(white: 1, alpha: 0.10))
    static let trackStrong = Color.adaptive(UIColor(hex: 0x151826, alpha: 0.20), UIColor(white: 1, alpha: 0.22))
    static let solid = Color.adaptive(UIColor.white, UIColor(hex: 0x0F0F0F))
    /// Erhabene Knöpfe auf einer Karte (− / +). Dunkel heller als die Karte, sonst wären sie unsichtbar.
    static let raised = Color.adaptive(UIColor.white, UIColor(hex: 0x2A2A2C))
    static let solidEdge = Color.adaptive(UIColor(hex: 0xD7DAE3), UIColor(hex: 0x050505))

    // Glas: nur noch für die Bedienebene (Knöpfe, Leisten), ruhiger als früher.
    static let glassTint = Color.adaptive(UIColor(white: 1, alpha: 0.55), UIColor(white: 1, alpha: 0.06))
    static let glassStroke = Color.adaptive(UIColor(white: 1, alpha: 0.95), UIColor(white: 1, alpha: 0.09))
    static let cardShadow = Color.adaptive(UIColor(hex: 0x1F2440, alpha: 0.12), UIColor.clear)

    // Akzent: Aktion und Streak. Heißt weiter „ember“, auch wenn die AppPalette anders gefärbt ist.
    static let ember = Color.palette { $1.accent }
    static let emberDeep = Color.palette { $1.accentDeep }
    static let emberSoft = Color.palette(lightAlpha: 0.12, darkAlpha: 0.18) { $1.accent }
    static let onAccent = Color.palette { $1.onAccent }

    // Datenfarbe: Diagramme und Fortschritt
    static let data = Color.palette { $1.data }
    static let dataSoft = Color.palette(lightAlpha: 0.14, darkAlpha: 0.16) { $1.data }
    /// Schrift auf einer Fläche in Daten- oder XP-Farbe.
    static let onData = Color.adaptive(UIColor.white, UIColor(hex: 0x0A0A0A))

    // XP und Level
    static let xp = Color.palette { $0.xp($1) }
    static let xpSoft = Color.palette(lightAlpha: 0.12, darkAlpha: 0.18) { $0.xp($1) }

    // Gold: Rekorde. Bedeutung statt AppPalette, bleibt in jeder AppPalette gleich.
    static let gold = Color.adaptive(UIColor(hex: 0xFFB020), UIColor(hex: 0xFFC247))
    static let goldSoft = Color.adaptive(UIColor(hex: 0xFFB020, alpha: 0.20), UIColor(hex: 0xFFC247, alpha: 0.14))
    static let goldInk = Color.adaptive(UIColor(hex: 0x6E4300), UIColor(hex: 0xFFD27A))

    // Status
    static let good = Color.adaptive(UIColor(hex: 0x16884C), UIColor(hex: 0x4CD08A))
    static let goodSoft = Color.adaptive(UIColor(hex: 0x16884C, alpha: 0.12), UIColor(hex: 0x4CD08A, alpha: 0.16))

    // Farblicht im Hintergrund, nur im hellen Modus
    static let glow = Color.palette(lightAlpha: 0.16) { $1.accent }

    /// Hantelscheibe in ihrer üblichen Wettkampffarbe (Scheiben-Rechner im Lift-Fenster).
    static func plate(_ kilos: Double) -> Color {
        switch kilos {
        case 25: return Color(uiColor: UIColor(hex: 0xD23B2C))
        case 20: return Color(uiColor: UIColor(hex: 0x2F6BD6))
        case 15: return Color(uiColor: UIColor(hex: 0xE8B923))
        case 10: return Color(uiColor: UIColor(hex: 0x2E9E5B))
        case 5: return Color.adaptive(UIColor(hex: 0xC9C5BC), UIColor(hex: 0xE8E4DC))
        case 2.5: return Color.adaptive(UIColor(hex: 0x3A3A3C), UIColor(hex: 0x6C6C70))
        default: return Color.adaptive(UIColor(hex: 0x8E9196), UIColor(hex: 0xB9BCBF))
        }
    }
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
