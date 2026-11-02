//
//  Components.swift
//
//  Wiederverwendbare Bausteine im App-Stil: Hintergrund mit Farblicht, Glas-Karte,
//  3D-Hauptbutton, runder Glas-Knopf, Pille, Filter-Chip, Fortschrittsbalken, Abschnitts-Überschrift.
//

import SwiftUI
import Foundation

// MARK: - Hintergrund mit Farblicht (Glas-Look)

/// Dunkel: OLED-Schwarz ohne Farblicht. Hell: ein weiches Licht im Akzent (Richtung „Aktuell reduziert“, 02.11.2026).
/// Das Licht ist ein fertiger Farbverlauf (`GlowSpot`) statt eines Kreises mit `.blur`, weil ein so großer
/// Weichzeichner bei jeder Bewegung neu gerechnet wird (Joshi, 26.10.2026: Wischen ruckelte).
struct GlowBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            Theme.bg
            if colorScheme == .light {
                GeometryReader { _ in
                    GlowSpot(color: Theme.glow, diameter: 280, blur: 70)
                        .position(x: 20, y: 150)
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

/// Ein weichgezeichneter Kreis als Farbverlauf. Die Helligkeit folgt der Kurve, die ein Gauß-Weichzeichner
/// an der Kante eines Kreises erzeugt: in der Mitte voll, am alten Kreisrand halb, nach 3 × `blur` aus.
private struct GlowSpot: View {
    let color: Color
    let diameter: CGFloat
    let blur: CGFloat

    var body: some View {
        let radius = Double(diameter / 2)
        let sigma = Double(blur)
        let reach = radius + 3 * sigma
        let stops = (0...12).map { step -> Gradient.Stop in
            let location = Double(step) / 12
            let distance = location * reach
            let strength = 0.5 * (1 + erf((radius - distance) / (sigma * 2.0.squareRoot())))
            return Gradient.Stop(color: color.opacity(strength), location: location)
        }
        Circle()
            .fill(RadialGradient(gradient: Gradient(stops: stops), center: .center, startRadius: 0, endRadius: reach))
            .frame(width: reach * 2, height: reach * 2)
    }
}

// MARK: - Glas-Karte

struct GlassCard: ViewModifier {
    var radius: CGFloat = 24
    var padding: CGFloat = 16
    @Environment(\.solidCards) private var solid

    @ViewBuilder
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        if solid {
            // Feste Fläche statt Glas: deutlich weniger Arbeit für die Grafik beim Scrollen und Animieren.
            // Apple sieht Glas ohnehin für die Bedienebene (Leisten, Knöpfe) vor, nicht für Inhalt.
            // Seit „Aktuell reduziert“ (02.11.2026) der Standard für alle Inhaltskarten.
            content
                .padding(padding)
                .background(shape.fill(Theme.solid))
                .overlay(shape.strokeBorder(Theme.track, lineWidth: 1))
        } else {
            content
                .padding(padding)
                .liquidGlass(in: shape)
        }
    }
}

private struct SolidCardsKey: EnvironmentKey {
    static let defaultValue = true
}

extension EnvironmentValues {
    /// Inhaltskarten (`glassCard`) als feste Fläche statt Glas zeichnen. Knöpfe behalten ihr Glas.
    var solidCards: Bool {
        get { self[SolidCardsKey.self] }
        set { self[SolidCardsKey.self] = newValue }
    }
}

extension View {
    func glassCard(radius: CGFloat = 24, padding: CGFloat = 16) -> some View {
        modifier(GlassCard(radius: radius, padding: padding))
    }
}

// MARK: - 3D-Button (Pulse-Stil)

struct ChunkyButtonStyle: ButtonStyle {
    var fill: Color = Theme.ember
    var edge: Color = Theme.emberDeep
    var height: CGFloat = 60

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        return configuration.label
            .font(.system(size: 19, weight: .heavy))
            .foregroundStyle(Theme.onAccent)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(shape.fill(fill))
            .background(shape.fill(edge).offset(y: pressed ? 1 : 5))
            .offset(y: pressed ? 4 : 0)
            .padding(.bottom, 5)
            .contentShape(shape)
            .animation(.spring(response: 0.12, dampingFraction: 0.7), value: pressed)
            // Spürbare Rückmeldung schon beim Berühren, nicht erst beim Loslassen.
            .onChange(of: pressed) { _, isPressed in
                if isPressed { Haptics.tap() }
            }
    }
}

/// Runder Glas-Knopf für Symbole.
struct IconCircleButtonStyle: ButtonStyle {
    var size: CGFloat = 44

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .bold))
            .foregroundStyle(Theme.fg)
            .frame(width: size, height: size)
            .liquidGlass(in: Circle(), interactive: true)
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

// MARK: - Pill / Chip

struct Pill: View {
    var text: String
    var systemImage: String? = nil
    var iconColor: Color = Theme.fg
    var background: Color = Theme.track

    var body: some View {
        HStack(spacing: 6) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(iconColor)
            }
            Text(text)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Theme.fg)
        }
        .padding(.horizontal, 12)
        .frame(height: 34)
        .background(Capsule().fill(background))
    }
}

struct FilterChip: View {
    var title: String
    var selected: Bool
    var selectedFill: Color = Theme.fg
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(selected ? Theme.bg : Theme.fg)
                .padding(.horizontal, 14)
                .frame(height: 36)
                .background(Capsule().fill(selected ? selectedFill : Color.clear))
                .overlay(Capsule().strokeBorder(selected ? Color.clear : Theme.trackStrong, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}

// MARK: - Fortschrittsbalken

struct ProgressBar: View {
    var value: Double
    var color: Color = Theme.data
    var height: CGFloat = 10

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track)
                Capsule()
                    .fill(color)
                    .frame(width: max(height, geo.size.width * min(max(value, 0), 1)))
                    .opacity(value <= 0 ? 0 : 1)
            }
        }
        .frame(height: height)
    }
}

// MARK: - Abschnitts-Überschrift

struct SectionTitle: View {
    var title: String
    var detail: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(size: 15, weight: .heavy))
                .foregroundStyle(Theme.fg)
            Spacer()
            if let detail {
                Text(detail)
                    .font(AppFont.label)
                    .foregroundStyle(Theme.muted)
            }
        }
    }
}
