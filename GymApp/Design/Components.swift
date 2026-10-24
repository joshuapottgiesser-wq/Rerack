import SwiftUI

// MARK: - Hintergrund mit Farblicht (Glas-Look)

struct GlowBackground: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Theme.bg
                Circle()
                    .fill(Theme.glowEmber)
                    .frame(width: 280, height: 280)
                    .blur(radius: 70)
                    .position(x: 20, y: 150)
                Circle()
                    .fill(Theme.glowViolet)
                    .frame(width: 260, height: 260)
                    .blur(radius: 75)
                    .position(x: geo.size.width + 10, y: geo.size.height * 0.45)
                Circle()
                    .fill(Theme.glowTeal)
                    .frame(width: 240, height: 240)
                    .blur(radius: 80)
                    .position(x: 110, y: geo.size.height + 20)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

// MARK: - Glas-Karte

struct GlassCard: ViewModifier {
    var radius: CGFloat = 24
    var padding: CGFloat = 16

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return content
            .padding(padding)
            .background(
                shape
                    .fill(.ultraThinMaterial)
                    .overlay(shape.fill(Theme.glassTint))
            )
            .overlay(shape.strokeBorder(Theme.glassStroke, lineWidth: 1))
            .shadow(color: Theme.cardShadow, radius: 16, x: 0, y: 10)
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
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(shape.fill(fill))
            .background(shape.fill(edge).offset(y: pressed ? 1 : 5))
            .offset(y: pressed ? 4 : 0)
            .padding(.bottom, 5)
            .animation(.spring(response: 0.18, dampingFraction: 0.7), value: pressed)
    }
}

/// Kleiner fester Knopf mit Kante, z. B. für − / +.
struct StepButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let shape = RoundedRectangle(cornerRadius: 15, style: .continuous)
        return configuration.label
            .font(.system(size: 22, weight: .bold))
            .foregroundStyle(Theme.fg)
            .frame(width: 56, height: 46)
            .background(shape.fill(Theme.solid))
            .background(shape.fill(Theme.solidEdge).offset(y: pressed ? 0 : 3))
            .offset(y: pressed ? 3 : 0)
            .padding(.bottom, 3)
            .animation(.spring(response: 0.15, dampingFraction: 0.7), value: pressed)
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
            .background(Circle().fill(.ultraThinMaterial).overlay(Circle().fill(Theme.glassTint)))
            .overlay(Circle().strokeBorder(Theme.glassStroke, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.6 : 1)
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
    var color: Color = Theme.violet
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

// MARK: - Ziel-Ringe

struct RingSpec: Identifiable {
    let id = UUID()
    let value: Double
    let color: Color
}

struct GoalRings: View {
    var rings: [RingSpec]
    var lineWidth: CGFloat = 12
    var gap: CGFloat = 3

    var body: some View {
        ZStack {
            ForEach(Array(rings.enumerated()), id: \.element.id) { index, ring in
                ZStack {
                    Circle()
                        .stroke(Theme.track, lineWidth: lineWidth)
                    Circle()
                        .trim(from: 0, to: min(max(ring.value, 0.001), 1))
                        .stroke(ring.color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                .padding(CGFloat(index) * (lineWidth + gap) + lineWidth / 2)
            }
        }
        .animation(.easeOut(duration: 0.8), value: rings.map(\.value))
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
