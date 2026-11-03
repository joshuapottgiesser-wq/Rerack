//
//  BadgeArt.swift
//
//  Zeichnet die Abzeichen aus „Runde 2“ (Design-Canvas, Reihe „Abzeichen“, Joshi 29.10.2026) mit `Canvas`.
//  Alle Maße sind in einem 120 × 120-Raster wie im Entwurf und werden auf die gewünschte Größe skaliert.
//  Material pro Stufe: gebürstete Bronze, Chrom, Gold mit Guilloche, Basalt mit Glutrissen,
//  holografisches Glas (Legendär). Bewegung (Holo, Glutrisse, Flamme) nur bei freigeschalteten Abzeichen
//  und nie mit „Bewegung reduzieren“.
//  Seit 03.11.2026 gibt es für jedes Abzeichen ein Bild aus Higgsfield (`Assets.xcassets/Badges`, `badge-<id>`,
//  transparenter Hintergrund). Ist es da, zeigt `BadgeArt` das Bild und legt bei Glut und Legendär ein
//  Schimmern darüber; die Zeichnung unten bleibt als Rückfall und für das versteckte Abzeichen („?“).
//

import SwiftUI
import UIKit

struct BadgeArt: View {
    let badge: AwardBadge
    var size: CGFloat = 84
    /// Dauerhafte Bewegung erlauben (Holo, Glut, Flamme). Aus, wo viele Abzeichen gleichzeitig sichtbar
    /// sind und es nicht ankommt, z. B. im Schmiede-Moment nach dem Import.
    var live = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let moving = live && !reduceMotion && badge.unlocked && BadgeRenderer.hasMotion(badge)
        Group {
            if let image = BadgeImages.image(for: badge) {
                image
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .overlay {
                        if moving {
                            BadgeShimmer(warm: badge.material == .glut)
                                .mask(image.resizable().scaledToFit())
                        }
                    }
            } else if moving {
                // 30 Bilder pro Sekunde reichen für langsames Schimmern und schonen den Akku.
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
                    canvas(time: timeline.date.timeIntervalSinceReferenceDate)
                }
            } else {
                canvas(time: 0)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private func canvas(time: Double) -> some View {
        Canvas { context, canvasSize in
            BadgeRenderer.draw(badge, in: &context, size: canvasSize, time: time)
        }
    }
}

// MARK: - Zeichnen

enum BadgeRenderer {
    static func hasMotion(_ badge: AwardBadge) -> Bool {
        if case .flame = badge.motif { return true }
        return badge.material == .glut || badge.material == .legend
    }

    static func draw(_ badge: AwardBadge, in context: inout GraphicsContext, size: CGSize, time: Double) {
        context.scaleBy(x: size.width / 120, y: size.height / 120)

        // Verstecktes Abzeichen vor dem Freischalten: nur ein Fragezeichen, kein Material.
        if badge.hidden && !badge.unlocked {
            let hex = Shapes.hex
            context.fill(hex, with: .color(hexColor(0x1A1E31)))
            context.stroke(hex, with: .color(hexColor(0x3A4060)), style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
            text(&context, "?", at: CGPoint(x: 60, y: 60), size: 50, color: hexColor(0x5E6488))
            return
        }

        let palette = Palette(badge.material)
        let shape = Shapes.shape(for: badge.motif)
        let face = shape.applying(scaleAroundCenter(0.84))

        // Körper und vertiefte Fläche
        context.fill(shape, with: .linearGradient(Gradient(colors: palette.body), startPoint: .zero, endPoint: CGPoint(x: 120, y: 120)))
        context.fill(face, with: .linearGradient(Gradient(colors: palette.face), startPoint: .zero, endPoint: CGPoint(x: 0, y: 120)))

        drawTexture(badge.material, shape: shape, in: &context, time: time)
        context.stroke(face, with: .color(.white.opacity(0.28)), lineWidth: 1.2)

        drawMotif(badge, palette: palette, shape: shape, in: &context, time: time)
    }

    // MARK: Material

    private static func drawTexture(_ material: BadgeMaterial, shape: Path, in context: inout GraphicsContext, time: Double) {
        context.drawLayer { layer in
            layer.clip(to: shape)
            switch material {
            case .bronze:
                // Gebürstet: feine waagerechte Linien.
                for y in stride(from: 0.0, to: 120, by: 3) {
                    layer.fill(Path(CGRect(x: 0, y: y, width: 120, height: 1)), with: .color(.white.opacity(0.10)))
                }
            case .silver:
                // Chrom: zwei harte Lichtreflexe.
                layer.fill(SVGPath.parse("M-10 30L40 -10L52 -10L2 30Z M30 130L110 50L118 58L38 138Z"), with: .color(.white.opacity(0.35)))
            case .gold:
                // Guilloche: versetzte Ringe.
                for k in 0..<12 {
                    let a = Double(k) * .pi / 6
                    let rect = CGRect(x: 60 + 6 * cos(a) - 40, y: 60 + 6 * sin(a) - 40, width: 80, height: 80)
                    layer.stroke(Path(ellipseIn: rect), with: .color(hexColor(0xFFF6D6).opacity(0.16)), lineWidth: 0.8)
                }
            case .glut:
                // Basalt mit Glutrissen, die langsam pulsieren.
                let pulse = time == 0 ? 0.8 : 0.55 + 0.45 * (0.5 + 0.5 * sin(2 * .pi * time / 2.4))
                layer.addFilter(.shadow(color: hexColor(0xFF6A2E), radius: 2.5))
                let cracks = SVGPath.parse("M8 34L24 40L30 30L44 36M112 76L96 70L92 82L78 78M20 96L34 88L40 100M98 22L88 30L92 40")
                layer.stroke(cracks, with: .color(hexColor(0xFF6A2E).opacity(pulse)),
                             style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
            case .legend:
                // Holografisches Glas: Regenbogenband, das langsam durchwandert.
                let shift = time == 0 ? 0 : (time / 7).truncatingRemainder(dividingBy: 1) * 240
                layer.blendMode = .screen
                layer.opacity = 0.38
                layer.translateBy(x: 60, y: 60)
                layer.rotate(by: .degrees(-30))
                layer.translateBy(x: -60 - shift, y: -60)
                let colors = [0xFF5FA2, 0xFFC247, 0x5FF0D0, 0x6EA8FF, 0xB77CFF, 0xFF5FA2, 0xFFC247, 0x5FF0D0, 0x6EA8FF, 0xB77CFF, 0xFF5FA2].map { hexColor(UInt32($0)) }
                layer.fill(Path(CGRect(x: -120, y: -40, width: 480, height: 200)),
                           with: .linearGradient(Gradient(colors: colors), startPoint: CGPoint(x: -120, y: 0), endPoint: CGPoint(x: 360, y: 0)))
            case .teal, .ice:
                break
            }
        }
        if material == .legend {
            context.stroke(shape, with: .color(.white.opacity(0.75)), lineWidth: 1.6)
        }
    }

    // MARK: Motive

    private static func drawMotif(_ badge: AwardBadge, palette: Palette, shape: Path, in context: inout GraphicsContext, time: Double) {
        let ink = palette.ink
        let ember = hexColor(0xFF6A2E)
        let gold = hexColor(0xFFC247)
        let cream = hexColor(0xFFF3C4)
        let bright = badge.material == .glut || badge.material == .legend
        let metal: GraphicsContext.Shading = bright
            ? .color(ink)
            : .linearGradient(Gradient(colors: palette.body), startPoint: .zero, endPoint: CGPoint(x: 120, y: 120))

        switch badge.motif {
        case let .barbell(plates, bend):
            let heights: [Double] = Array([46, 40, 34, 28, 24].prefix(plates))
            for sign in [-1.0, 1.0] {
                context.drawLayer { side in
                    side.translateBy(x: 60, y: 56)
                    side.rotate(by: .degrees(sign * bend))
                    side.translateBy(x: -60, y: -56)
                    side.stroke(line(60, 56, 60 + sign * 42, 56), with: .color(ink), style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
                    let x = 60 + sign * 20
                    for (k, h) in heights.enumerated() {
                        let w = 6.0
                        let left = x + sign * Double(k) * 7 - (sign < 0 ? w : 0)
                        let plate = Path(roundedRect: CGRect(x: left, y: 56 - h / 2, width: w, height: h), cornerRadius: 1.6)
                        side.fill(plate, with: metal)
                        side.stroke(plate, with: .color(.black.opacity(0.35)), lineWidth: 0.6)
                    }
                    side.fill(Path(roundedRect: CGRect(x: x - sign * 3 - 2, y: 49, width: 4, height: 14), cornerRadius: 1), with: .color(ink))
                }
            }
            context.stroke(line(52, 56, 68, 56), with: .color(ink), style: StrokeStyle(lineWidth: 3.2, dash: [1.2, 1.2]))
            text(&context, badge.label, at: CGPoint(x: 60, y: 92), size: 17, color: ink)

        case let .tally(groups):
            let rows = (groups + 2) / 3
            for g in 0..<groups {
                let r = g / 3, c = g % 3
                let columns = min(3, groups - r * 3)
                let x0 = 60 - Double(columns * 22) / 2 + Double(c * 22) + 2
                let y0 = rows > 1 ? 30 + Double(r * 22) : 36
                for k in 0..<4 {
                    let x = x0 + Double(k) * 4.2
                    context.stroke(line(x, y0, x + 0.8, y0 + 15), with: .color(ink), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                }
                context.stroke(line(x0 - 2, y0 + 13, x0 + 15, y0 + 3), with: .color(ink), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
            }
            text(&context, badge.label, at: CGPoint(x: 60, y: 90), size: 17, color: ink)

        case let .flame(scale):
            // Leichtes Flackern von unten, nur wenn sich etwas bewegen darf.
            let flicker = time == 0 ? 1 : 1 + 0.04 * sin(2 * .pi * time / 1.6)
            context.drawLayer { flame in
                flame.translateBy(x: 60, y: 84)
                flame.scaleBy(x: scale * (2 - flicker), y: scale * flicker)
                flame.translateBy(x: -60, y: -84)
                flame.fill(SVGPath.parse("M60 34C70 48 80 56 80 70C80 80 71 88 60 88C49 88 40 80 40 70C40 61 45 55 50 49C51 57 55 61 58 61C56 52 55 42 60 34Z"), with: .color(ember))
                flame.fill(SVGPath.parse("M60 52C66 60 71 65 71 72C71 78 66 83 60 83C54 83 49 78 49 72C49 66 55 61 60 52Z"), with: .color(gold))
                flame.fill(SVGPath.parse("M60 64C63 68 65 71 65 74C65 77 63 79 60 79C57 79 55 77 55 74C55 71 58 68 60 64Z"), with: .color(cream))
            }
            text(&context, badge.label, at: CGPoint(x: 60, y: 99), size: 13, color: ink)

        case .risingPlate:
            context.drawLayer { glow in
                glow.clip(to: shape)
                glow.opacity = 0.9
                glow.fill(Path(CGRect(x: 10, y: 62, width: 100, height: 52)),
                          with: .linearGradient(Gradient(colors: [gold, ember, ember.opacity(0)]), startPoint: CGPoint(x: 0, y: 114), endPoint: CGPoint(x: 0, y: 62)))
            }
            context.stroke(Path(ellipseIn: CGRect(x: 30, y: 30, width: 60, height: 60)), with: .color(.white.opacity(0.7)), lineWidth: 2)
            context.stroke(Path(ellipseIn: CGRect(x: 54, y: 54, width: 12, height: 12)), with: .color(.white), lineWidth: 2)
            context.fill(SVGPath.parse("M60 22L74 40H66V54H54V40H46Z"), with: .color(.white))

        case .crown:
            let crown = SVGPath.parse("M34 74L40 42L52 58L60 34L68 58L80 42L86 74Z")
            context.fill(crown, with: .color(gold))
            context.stroke(crown, with: .color(cream), style: StrokeStyle(lineWidth: 1.4, lineJoin: .round))
            context.fill(Path(ellipseIn: CGRect(x: 57, y: 31, width: 6, height: 6)), with: .color(cream))
            context.stroke(line(28, 86, 92, 86), with: .color(gold), style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
            text(&context, badge.label, at: CGPoint(x: 60, y: 98), size: 10, color: .white)

        case .phoenix:
            context.fill(SVGPath.parse("M60 92C52 80 50 68 60 50C70 68 68 80 60 92Z"), with: .color(gold))
            context.fill(SVGPath.parse("M58 62C44 48 30 46 18 50C30 54 38 62 42 74C46 68 52 64 58 62Z"), with: .color(ember))
            context.fill(SVGPath.parse("M62 62C76 48 90 46 102 50C90 54 82 62 78 74C74 68 68 64 62 62Z"), with: .color(ember))
            context.fill(Path(ellipseIn: CGRect(x: 54, y: 34, width: 12, height: 12)), with: .color(cream))
            context.stroke(SVGPath.parse("M60 34L56 26M60 34L64 26M60 34V24"), with: .color(cream), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))

        case let .treeRings(years):
            let count = years * 2 + 2
            for k in 0..<count {
                let r = 6 + Double(k) * (38 / Double(count))
                let strong = k % 2 == 1
                context.stroke(Shapes.wobble(cx: 60, cy: 58, r: r, amp: 0.9 + Double(k) * 0.12, seed: Double(k) * 0.9, points: 14),
                               with: .color(ink.opacity(strong ? 0.85 : 0.3)), lineWidth: strong ? 1.8 : 0.9)
            }
            context.stroke(line(60, 58, 96, 40), with: .color(.black.opacity(0.45)), lineWidth: 1.4)
            text(&context, badge.label, at: CGPoint(x: 60, y: 104), size: 12, color: ink)

        case let .mountain(height):
            let p = 86 - height
            let mountain = SVGPath.parse("M14 92L40 \(p + 22)L52 \(p + 30)L60 \(p)L76 \(p + 20)L84 \(p + 14)L106 92Z")
            context.fill(mountain, with: bright ? .color(ink.opacity(0.85)) : metal)
            context.stroke(mountain, with: .color(.black.opacity(0.3)), style: StrokeStyle(lineWidth: 0.8, lineJoin: .round))
            context.fill(SVGPath.parse("M60 \(p)L66 \(p + 8)L62 \(p + 7)L58 \(p + 11)L55 \(p + 7)Z"), with: .color(.white.opacity(0.85)))
            context.stroke(line(60, p, 60, p - 14), with: .color(ink), lineWidth: 1.8)
            context.fill(SVGPath.parse("M60 \(p - 14)H71L68 \(p - 10.5)L71 \(p - 7)H60Z"), with: .color(ember))
            text(&context, badge.label, at: CGPoint(x: 60, y: 101), size: 14, color: ink)

        case .bolt:
            var ring = Path()
            ring.addArc(center: CGPoint(x: 60, y: 56), radius: 34, startAngle: .degrees(-90), endAngle: .degrees(208), clockwise: false)
            context.stroke(ring, with: .color(ink.opacity(0.55)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            let bolt = SVGPath.parse("M66 18L44 62H58L50 98L78 50H63L72 18Z")
            context.fill(bolt, with: .color(gold))
            context.stroke(bolt, with: .color(cream), style: StrokeStyle(lineWidth: 1.2, lineJoin: .round))
            context.fill(Path(ellipseIn: CGRect(x: 32, y: 32, width: 4, height: 4)), with: .color(ink))
            context.fill(Path(ellipseIn: CGRect(x: 25.6, y: 42.6, width: 2.8, height: 2.8)), with: .color(ink))
            text(&context, badge.label, at: CGPoint(x: 88, y: 93), size: 15, color: ink)

        case .track:
            for k in 0..<3 {
                let inset = Double(k) * 7
                let lane = Path(roundedRect: CGRect(x: 16 + inset, y: 28 + inset, width: 88 - 2 * inset, height: 64 - 2 * inset),
                                cornerRadius: max(4, 32 - inset))
                context.stroke(lane, with: .color(ink.opacity(0.5 - Double(k) * 0.12)), lineWidth: 1.2)
            }
            context.stroke(SVGPath.parse("M24 60L42 60L48 46L56 74L63 38L70 66L75 60L96 60"), with: .color(ember),
                           style: StrokeStyle(lineWidth: 3.4, lineCap: .round, lineJoin: .round))
            text(&context, badge.label, at: CGPoint(x: 60, y: 96), size: 13, color: ink)

        case .flag:
            context.stroke(line(42, 28, 42, 92), with: .color(ink), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
            context.fill(SVGPath.parse("M44 30H86L78 44L86 58H44Z"), with: .color(ink))
            context.fill(SVGPath.parse("M50 30H58V37H50ZM66 30H74V37H66ZM58 37H66V44H58ZM50 44H58V51H50ZM66 44H74V51H66ZM58 51H66V58H58Z"),
                         with: .color(hexColor(0x05201C).opacity(0.8)))

        case .footprint:
            context.fill(SVGPath.parse("M50 34C58 32 64 40 63 52C62 62 58 70 52 70C45 70 42 62 42 52C42 42 44 36 50 34Z"), with: .color(ink))
            context.fill(SVGPath.parse("M48 76C54 74 60 78 59 85C58 90 54 92 50 92C45 92 43 88 43 84C43 80 45 77 48 76Z"), with: .color(ink))
            context.fill(SVGPath.parse("M72 28C78 27 82 33 81 42C80 50 77 55 72 55C67 55 65 50 65 43C65 35 67 29 72 28Z"), with: .color(ink.opacity(0.45)))
            text(&context, "1", at: CGPoint(x: 84, y: 91), size: 15, color: ink)

        case .sunrise:
            for degrees in [15.0, 50, 90, 130, 165] {
                let a = degrees * .pi / 180
                context.stroke(line(60 + 28 * cos(a), 72 - 28 * sin(a), 60 + 40 * cos(a), 72 - 40 * sin(a)),
                               with: .color(gold), style: StrokeStyle(lineWidth: 3.6, lineCap: .round))
            }
            var sun = Path()
            sun.addArc(center: CGPoint(x: 60, y: 72), radius: 22, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            sun.closeSubpath()
            context.fill(sun, with: .color(gold))
            context.stroke(line(22, 74, 98, 74), with: .color(ink), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            context.stroke(SVGPath.parse("M30 74V60M90 74V60M26 60H34M86 60H94"), with: .color(ink), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
            text(&context, badge.label, at: CGPoint(x: 60, y: 96), size: 12, color: ink)

        case .balance:
            let violet = hexColor(0x9C88FF), teal = hexColor(0x2FD3BF)
            var right = Path()
            right.move(to: CGPoint(x: 60, y: 18))
            right.addArc(center: CGPoint(x: 60, y: 60), radius: 42, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
            right.addArc(center: CGPoint(x: 60, y: 81), radius: 21, startAngle: .degrees(90), endAngle: .degrees(270), clockwise: false)
            right.addArc(center: CGPoint(x: 60, y: 39), radius: 21, startAngle: .degrees(90), endAngle: .degrees(-90), clockwise: true)
            right.closeSubpath()
            var left = Path()
            left.move(to: CGPoint(x: 60, y: 18))
            left.addArc(center: CGPoint(x: 60, y: 60), radius: 42, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: true)
            left.addArc(center: CGPoint(x: 60, y: 81), radius: 21, startAngle: .degrees(90), endAngle: .degrees(-90), clockwise: true)
            left.addArc(center: CGPoint(x: 60, y: 39), radius: 21, startAngle: .degrees(90), endAngle: .degrees(270), clockwise: false)
            left.closeSubpath()
            context.fill(right, with: .color(violet))
            context.fill(left, with: .color(teal))
            context.fill(Path(ellipseIn: CGRect(x: 54, y: 33, width: 12, height: 12)), with: .color(teal))
            context.fill(Path(ellipseIn: CGRect(x: 54, y: 75, width: 12, height: 12)), with: .color(violet))
            text(&context, "L", at: CGPoint(x: 42, y: 61), size: 14, color: hexColor(0x0B0D16))
            text(&context, "R", at: CGPoint(x: 78, y: 61), size: 14, color: hexColor(0x0B0D16))

        case .mystery:
            context.fill(SVGPath.parse("M60 26L65 52L90 57L65 62L60 88L55 62L30 57L55 52Z"), with: .color(gold))
            context.fill(Path(ellipseIn: CGRect(x: 85, y: 29, width: 6, height: 6)), with: .color(.white))
            context.fill(Path(ellipseIn: CGRect(x: 29.6, y: 81.6, width: 4.8, height: 4.8)), with: .color(.white.opacity(0.8)))

        case .snow:
            for k in 0..<6 {
                context.drawLayer { arm in
                    arm.translateBy(x: 60, y: 60)
                    arm.rotate(by: .degrees(Double(k) * 60))
                    arm.translateBy(x: -60, y: -60)
                    arm.stroke(line(60, 60, 60, 22), with: .color(ink), style: StrokeStyle(lineWidth: 3.6, lineCap: .round))
                    arm.stroke(SVGPath.parse("M52 30L60 37L68 30"), with: .color(ink), style: StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round))
                }
            }
            context.fill(Path(ellipseIn: CGRect(x: 50, y: 50, width: 20, height: 20)), with: .color(ember))
            context.fill(Path(ellipseIn: CGRect(x: 55, y: 55, width: 10, height: 10)), with: .color(gold))
        }
    }

    // MARK: Hilfen

    private static func line(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: x1, y: y1))
        path.addLine(to: CGPoint(x: x2, y: y2))
        return path
    }

    /// Text mittig an `point` (Mitte der Zeile, nicht Grundlinie).
    private static func text(_ context: inout GraphicsContext, _ string: String, at point: CGPoint, size: CGFloat, color: Color) {
        guard !string.isEmpty else { return }
        let resolved = context.resolve(Text(string)
            .font(.system(size: size, weight: .heavy).width(.condensed))
            .foregroundStyle(color))
        context.draw(resolved, at: point, anchor: .center)
    }

    private static func scaleAroundCenter(_ factor: CGFloat) -> CGAffineTransform {
        CGAffineTransform(translationX: 60, y: 60).scaledBy(x: factor, y: factor).translatedBy(x: -60, y: -60)
    }

    static func hexColor(_ hex: UInt32) -> Color {
        Color(uiColor: UIColor(hex: hex))
    }
}

// MARK: - Farben pro Material

private struct Palette {
    let body: [Color]
    let face: [Color]
    let ink: Color

    init(_ material: BadgeMaterial) {
        let c = BadgeRenderer.hexColor
        switch material {
        case .bronze: body = [c(0xF3C08F), c(0xB8723F), c(0x5E3216)]; face = [c(0x6B3A1A), c(0x3A1D0B)]; ink = c(0xFFE4CC)
        case .silver: body = [c(0xFFFFFF), c(0x8E99AC), c(0xF4F7FB), c(0x4E5A6D)]; face = [c(0x3A4354), c(0x1C222E)]; ink = c(0xF5F8FC)
        case .gold: body = [c(0xFFF3C4), c(0xFFC247), c(0xA86A00)]; face = [c(0x5A3A00), c(0x2E1D00)]; ink = c(0xFFF1C9)
        case .glut: body = [c(0x3B1C14), c(0x1E0D08), c(0x0F0604)]; face = [c(0x24100A), c(0x0D0503)]; ink = c(0xFFD3B8)
        case .legend: body = [c(0x2B1F55), c(0x150E2E), c(0x0A0718)]; face = [c(0x120B26), c(0x07050F)]; ink = .white
        case .teal: body = [c(0xC8FFF6), c(0x2FD3BF), c(0x0B5A50)]; face = [c(0x0B3A33), c(0x05201C)]; ink = c(0xE6FFFB)
        case .ice: body = [c(0xF2FBFF), c(0x7FD3F5), c(0x1B4E6B)]; face = [c(0x0E2A3D), c(0x06141F)]; ink = c(0xF2FBFF)
        }
    }
}

extension BadgeMaterial {
    /// Farbe für Leuchten, Ring und Funken beim Schmieden.
    var glow: Color {
        let c = BadgeRenderer.hexColor
        switch self {
        case .bronze: return c(0xD68A52)
        case .silver: return c(0xCDD7E8)
        case .gold: return c(0xFFC247)
        case .glut: return c(0xFF6A2E)
        case .legend: return c(0x8CAAFF)
        case .teal: return c(0x2FD3BF)
        case .ice: return c(0x7FD3F5)
        }
    }
}

// MARK: - Formen

private enum Shapes {
    static let plaque = Path(roundedRect: CGRect(x: 6, y: 6, width: 108, height: 108), cornerRadius: 30, style: .continuous)
    static let circle = Path(ellipseIn: CGRect(x: 6, y: 6, width: 108, height: 108))
    static let arch = SVGPath.parse("M60 4C86 4 106 24 106 52V104Q106 114 96 114H24Q14 114 14 104V52C14 24 34 4 60 4Z")
    static let peak = SVGPath.parse("M60 4L112 40Q116 43 114 48L102 104Q100 114 90 114H30Q20 114 18 104L6 48Q4 43 8 40Z")
    static let track = Path(roundedRect: CGRect(x: 4, y: 16, width: 112, height: 88), cornerRadius: 44, style: .continuous)
    static let shield = SVGPath.parse("M60 5L106 20V56C106 86 86 104 60 115C34 104 14 86 14 56V20Z")
    static let hex = SVGPath.parse("M60 4L109 32V88L60 116L11 88V32Z")
    static let slice = wobble(cx: 60, cy: 60, r: 52, amp: 2.2, seed: 0.8, points: 16)

    static func shape(for motif: BadgeMotif) -> Path {
        switch motif {
        case .barbell, .sunrise: return plaque
        case .tally, .risingPlate, .bolt, .flag, .footprint, .balance: return circle
        case .flame: return arch
        case .crown: return shield
        case .phoenix, .mystery, .snow: return hex
        case .treeRings: return slice
        case .mountain: return peak
        case .track: return track
        }
    }

    /// Unregelmäßiger Kreis wie ein Baumquerschnitt, weich durch die Mittelpunkte gezogen.
    static func wobble(cx: Double, cy: Double, r: Double, amp: Double, seed: Double, points n: Int) -> Path {
        let pts: [CGPoint] = (0..<n).map { k in
            let a = 2 * Double.pi * Double(k) / Double(n)
            let rr = r + amp * sin(3 * a + seed) + amp * 0.6 * cos(5 * a + seed * 1.7)
            return CGPoint(x: cx + rr * cos(a), y: cy + rr * sin(a))
        }
        func mid(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }
        var path = Path()
        path.move(to: mid(pts[n - 1], pts[0]))
        for k in 0..<n {
            path.addQuadCurve(to: mid(pts[k], pts[(k + 1) % n]), control: pts[k])
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - SVG-Pfade

/// Liest einfache SVG-Pfade (nur absolute Befehle M, L, H, V, C, Q, Z), damit die Formen aus dem
/// Entwurf 1:1 übernommen werden können.
enum SVGPath {
    static func parse(_ d: String) -> Path {
        var tokens: [String] = []
        var number = ""
        func flush() {
            if !number.isEmpty { tokens.append(number); number = "" }
        }
        for char in d {
            if "MLHVCQZ".contains(char) {
                flush()
                tokens.append(String(char))
            } else if char == "-" {
                // Minus beginnt eine neue Zahl (außer direkt nach einem Exponenten, den es hier nicht gibt).
                flush()
                number.append(char)
            } else if char.isNumber || char == "." {
                number.append(char)
            } else {
                flush()
            }
        }
        flush()

        var path = Path()
        var index = 0
        var command = "M"
        var current = CGPoint.zero
        func next() -> CGFloat {
            defer { index += 1 }
            return CGFloat(Double(tokens[index]) ?? 0)
        }
        func point() -> CGPoint { CGPoint(x: next(), y: next()) }

        while index < tokens.count {
            if Double(tokens[index]) == nil {
                command = tokens[index]
                index += 1
                if command == "Z" {
                    path.closeSubpath()
                    continue
                }
            }
            guard index < tokens.count, Double(tokens[index]) != nil else { continue }
            switch command {
            case "M":
                current = point()
                path.move(to: current)
                command = "L" // weitere Zahlenpaare nach M sind Linien
            case "L":
                current = point()
                path.addLine(to: current)
            case "H":
                current = CGPoint(x: next(), y: current.y)
                path.addLine(to: current)
            case "V":
                current = CGPoint(x: current.x, y: next())
                path.addLine(to: current)
            case "C":
                let c1 = point(), c2 = point()
                current = point()
                path.addCurve(to: current, control1: c1, control2: c2)
            case "Q":
                let c = point()
                current = point()
                path.addQuadCurve(to: current, control: c)
            default:
                index += 1
            }
        }
        return path
    }
}

// MARK: - Bilder aus Higgsfield

enum BadgeImages {
    /// Bild eines Abzeichens, falls im Asset-Katalog vorhanden. Das versteckte Abzeichen zeigt vor dem
    /// Freischalten weiter das gezeichnete Fragezeichen, sonst wäre das Geheimnis gelüftet.
    static func image(for badge: AwardBadge) -> Image? {
        guard !(badge.hidden && !badge.unlocked) else { return nil }
        let name = "badge-" + badge.id
        guard UIImage(named: name) != nil else { return nil }
        return Image(name)
    }
}

/// Langsamer Lichtstreifen über dem Bild: weiß bei Legendär (Holo), warm bei Glut.
private struct BadgeShimmer: View {
    let warm: Bool

    var body: some View {
        // 30 Bilder pro Sekunde reichen für langsames Schimmern und schonen den Akku.
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
            let period = 3.4
            let phase = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: period) / period
            GeometryReader { geo in
                LinearGradient(colors: [.clear, (warm ? Color.orange : Color.white).opacity(0.45), .clear],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(width: geo.size.width * 0.45, height: geo.size.height * 1.8)
                    .rotationEffect(.degrees(20))
                    .offset(x: -geo.size.width * 0.6 + phase * geo.size.width * 1.9, y: -geo.size.height * 0.4)
            }
        }
        .blendMode(.plusLighter)
        .allowsHitTesting(false)
    }
}
