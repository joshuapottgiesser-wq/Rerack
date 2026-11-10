import SwiftUI

// Übungs-Icons (Joshi, 10.11.2026): einfarbige Figur als Standbild in der typischen Halteposition,
// Geräte grau, Gewichte im Akzent der Palette. Entwurf und Export: design/uebungs-icons/.
// Die Pfade kommen aus `ExerciseFigureData` (48 × 48-Raster) und werden mit Canvas gezeichnet,
// damit sie in jeder Größe scharf sind und Hell/Dunkel sowie die Palette mitgehen.

/// Kachel mit Übungs-Figur. Übungen ohne eigene Figur (eigene, importierte) bekommen ein neutrales Hantel-Symbol.
struct ExerciseFigureTile: View {
    let name: String
    var size: CGFloat = 44

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
                .fill(FigurePalette.tile)
            if let layers = ExerciseFigureLibrary.layers(for: name) {
                ExerciseFigureCanvas(layers: layers)
                    .padding(size * 0.06)
            } else {
                Image(systemName: "dumbbell.fill")
                    .font(.system(size: size * 0.36, weight: .semibold))
                    .foregroundStyle(FigurePalette.equip)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Zeichnet die Ebenen einer Figur in der Reihenfolge aus dem Entwurf.
struct ExerciseFigureCanvas: View {
    let layers: [ExerciseFigureLayer]
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(AppPalette.storageKey) private var palette = AppPalette.ember.rawValue

    var body: some View {
        // Farbschema und Palette lesen, damit die Figur beim Umschalten neu gezeichnet wird.
        let _ = (colorScheme, palette)
        Canvas { context, canvasSize in
            let k = min(canvasSize.width, canvasSize.height) / 48
            context.translateBy(x: (canvasSize.width - 48 * k) / 2, y: (canvasSize.height - 48 * k) / 2)
            context.scaleBy(x: k, y: k)
            for layer in layers {
                layer.draw(in: context)
            }
        }
    }
}

enum FigurePalette {
    static let person = Color.adaptive(UIColor(hex: 0x262A38), UIColor(hex: 0xE4E6EE))
    static let equip = Color.adaptive(UIColor(hex: 0xA3A8B6), UIColor(hex: 0x5C6070))
    static let equipDeep = Color.adaptive(UIColor(hex: 0x7C8190), UIColor(hex: 0x3E414C))
    /// Kachelgrund; die feine Kontur um Arm und Bein vorn hat dieselbe Farbe.
    static let tile = Color.adaptive(UIColor(hex: 0xECEEF3), UIColor(hex: 0x1F1F21))
}

struct ExerciseFigureLayer {
    enum Role: String {
        case person, near, equip, floor, equipFill, equipDeep, weight, ring, hole, line
    }

    let role: Role
    let width: CGFloat
    let path: Path

    func draw(in context: GraphicsContext) {
        let round = StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
        switch role {
        case .person:
            context.fill(path, with: .color(FigurePalette.person))
        case .near:
            // Arm und Bein vorn: Kontur in Kachelfarbe unter der Fläche, damit sie sich vom Rumpf abheben.
            context.stroke(path, with: .color(FigurePalette.tile), style: StrokeStyle(lineWidth: width, lineJoin: .round))
            context.fill(path, with: .color(FigurePalette.person))
        case .equip:
            context.stroke(path, with: .color(FigurePalette.equip), style: round)
        case .floor:
            context.stroke(path, with: .color(FigurePalette.equip.opacity(0.6)), style: round)
        case .equipFill:
            context.fill(path, with: .color(FigurePalette.equip))
        case .equipDeep:
            context.fill(path, with: .color(FigurePalette.equipDeep))
        case .weight:
            context.fill(path, with: .color(Theme.ember))
        case .hole:
            context.fill(path, with: .color(FigurePalette.tile))
        case .ring:
            context.stroke(path, with: .color(FigurePalette.tile.opacity(0.55)), style: StrokeStyle(lineWidth: width))
        case .line:
            context.stroke(path, with: .color(FigurePalette.tile), style: StrokeStyle(lineWidth: width))
        }
    }
}

enum ExerciseFigureLibrary {
    /// Einmal beim ersten Zugriff eingelesen (25 Figuren, wenige Millisekunden).
    static let all: [String: [ExerciseFigureLayer]] = ExerciseFigureData.figures.mapValues(parse)

    /// Figur zum gespeicherten (deutschen) Übungsnamen.
    static func layers(for name: String) -> [ExerciseFigureLayer]? {
        all[name]
    }

    static func parse(_ text: String) -> [ExerciseFigureLayer] {
        text.split(separator: "\n").compactMap { rawLine in
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            let parts = line.split(separator: " ", maxSplits: 2)
            guard parts.count == 3,
                  let role = ExerciseFigureLayer.Role(rawValue: String(parts[0])),
                  let width = Double(parts[1]) else { return nil }
            return ExerciseFigureLayer(role: role, width: CGFloat(width), path: path(from: String(parts[2])))
        }
    }

    /// Liest Pfade mit absoluten M, L, C und Z (so schreibt sie der Export).
    static func path(from d: String) -> Path {
        var path = Path()
        var command: Character = " "
        var numbers: [CGFloat] = []
        var token = ""

        func flushToken() {
            if !token.isEmpty, let value = Double(token) {
                numbers.append(CGFloat(value))
            }
            token = ""
        }

        func apply() {
            switch command {
            case "M" where numbers.count >= 2:
                path.move(to: CGPoint(x: numbers[0], y: numbers[1]))
            case "L" where numbers.count >= 2:
                path.addLine(to: CGPoint(x: numbers[0], y: numbers[1]))
            case "C" where numbers.count >= 6:
                path.addCurve(to: CGPoint(x: numbers[4], y: numbers[5]),
                              control1: CGPoint(x: numbers[0], y: numbers[1]),
                              control2: CGPoint(x: numbers[2], y: numbers[3]))
            case "Z":
                path.closeSubpath()
            default:
                break
            }
            numbers.removeAll(keepingCapacity: true)
        }

        for ch in d {
            if ch == "M" || ch == "L" || ch == "C" || ch == "Z" {
                flushToken()
                apply()
                command = ch
            } else if ch == " " || ch == "," {
                flushToken()
            } else if ch == "-" && !token.isEmpty {
                flushToken()
                token.append(ch)
            } else {
                token.append(ch)
            }
        }
        flushToken()
        apply()
        return path
    }
}

#Preview {
    ScrollView {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 64))], spacing: 12) {
            ForEach(ExerciseFigureData.figures.keys.sorted(), id: \.self) { name in
                ExerciseFigureTile(name: name, size: 64)
            }
            ExerciseFigureTile(name: "Eigene Übung", size: 64)
        }
        .padding()
    }
    .background(Theme.bg)
}
