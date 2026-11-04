//
//  BadgeTile.swift
//
//  Ein Abzeichen mit Name und Fortschritt, in „Erfolge“ und im Schmiede-Moment nach dem Import.
//  Gesperrt: grau, füllt sich von unten bis zum Fortschritt, darunter Balken und „62 / 150“.
//  Wird `showUnlocked` wahr, wird das Abzeichen geschmiedet: kurzes Aufglühen, Federn von 94 % auf volle
//  Größe, ein Ring und Funken laufen nach außen. Die Grafik mit dem Effekt steckt seit 04.11.2026 in
//  `ForgingBadgeArt` (weiter unten), damit das Pop-up im Abschluss (`BadgeUnlockView`) sie mitnutzt.
//  Bewegung nach Emil Kowalskis Skill `animate` (Werte aus `Motion`); mit „Bewegung reduzieren“ nur der
//  Farbwechsel.
//

import SwiftUI

struct BadgeTile: View {
    let badge: AwardBadge
    /// Farbig zeigen. Getrennt von `badge.unlocked`, damit ein frisch verdientes Abzeichen erst grau
    /// erscheinen und dann geschmiedet werden kann.
    let showUnlocked: Bool
    var size: CGFloat = 84
    /// Dauerhafte Bewegung (Holo, Glut) erlauben.
    var live = true
    var showsProgress = true

    var body: some View {
        VStack(spacing: 6) {
            art
                .padding(.bottom, 2)

            Text(badge.title)
                .font(.system(size: 13, weight: .heavy))
                .foregroundStyle(showUnlocked ? Theme.fg : Theme.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(badge.detail)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .fixedSize(horizontal: false, vertical: true)

            if showsProgress && !showUnlocked && !badge.progressText.isEmpty {
                VStack(spacing: 3) {
                    ProgressBar(value: badge.progress, color: Theme.ember, height: 5)
                        .frame(maxWidth: 76)
                    Text(badge.progressText)
                        .font(.system(size: 11, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(badge.title), \(badge.detail)")
        .accessibilityValue(accessibilityState)
    }

    private var accessibilityState: String {
        if showUnlocked { return L("freigeschaltet", "unlocked") + ", " + badge.materialLabel }
        if badge.progressText.isEmpty { return L("noch gesperrt", "locked") }
        return L("noch gesperrt, \(badge.progressText)", "locked, \(badge.progressText)")
    }

    private var art: some View {
        ForgingBadgeArt(badge: badge, showUnlocked: showUnlocked, size: size, live: live)
    }
}

/// Grafik eines Abzeichens mit Schmiede-Effekt, ohne Texte. Geteilt von `BadgeTile` („Erfolge“, Import) und
/// `BadgeUnlockView` (Pop-up im Abschluss, 04.11.2026). Wird `showUnlocked` wahr, glüht das Abzeichen kurz auf,
/// federt von 94 % auf volle Größe (Feder kommt vom Aufrufer, `Motion.alive`), Ring und Funken laufen nach
/// außen. Mit „Bewegung reduzieren“ nur der Farbwechsel.
struct ForgingBadgeArt: View {
    let badge: AwardBadge
    let showUnlocked: Bool
    var size: CGFloat = 84
    /// Dauerhafte Bewegung (Holo, Glut) erlauben.
    var live = true
    /// Schloss unten rechts, solange es grau ist. Im Pop-up aus, dort ist es schon verdient.
    var showsLock = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            burst
            BadgeArt(badge: badge, size: size, live: live && showUnlocked)
                .saturation(showUnlocked ? 1 : 0)
                .brightness(showUnlocked ? 0 : -0.18)
                .overlay(alignment: .top) {
                    // Füllstand: Der noch nicht erreichte Teil liegt im Schatten.
                    if !showUnlocked {
                        Rectangle()
                            .fill(Color.black.opacity(0.5))
                            .frame(height: size * (1 - badge.progress))
                    }
                }
                .mask { BadgeArt(badge: badge, size: size, live: false) }
                .opacity(showUnlocked ? 1 : 0.62)
                // Aufglühen beim Schmieden, endet wieder bei normaler Helligkeit.
                .keyframeAnimator(initialValue: 0.0, trigger: showUnlocked) { view, glow in
                    view.brightness(glow)
                } keyframes: { _ in
                    KeyframeTrack {
                        CubicKeyframe(reduceMotion || !showUnlocked ? 0 : 0.5, duration: 0.1)
                        CubicKeyframe(0, duration: 0.4)
                    }
                }
                .shadow(color: showUnlocked ? badge.material.glow.opacity(0.45) : .clear, radius: 10, y: 6)

            if showsLock && !showUnlocked {
                Image(systemName: "lock.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Theme.muted)
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(Theme.solid))
                    .overlay(Circle().strokeBorder(Theme.trackStrong, lineWidth: 1))
                    .offset(x: size * 0.36, y: size * 0.38)
            }
        }
        .frame(width: size, height: size)
        .scaleEffect(showUnlocked || reduceMotion ? 1 : 0.94)
    }

    /// Ring und Funken, die beim Schmieden nach außen laufen. Davor und danach unsichtbar.
    private var burst: some View {
        Color.clear
            .frame(width: size, height: size)
            .keyframeAnimator(initialValue: BurstFrame(), trigger: showUnlocked) { _, frame in
                ZStack {
                    Circle()
                        .stroke(badge.material.glow, lineWidth: 2.5)
                        .frame(width: size, height: size)
                        .scaleEffect(frame.ring)
                        .opacity(frame.ringOpacity)
                    ForEach(0..<8, id: \.self) { k in
                        let angle = Double(k) * .pi / 4
                        Circle()
                            .fill(badge.material.glow)
                            .frame(width: 4, height: 4)
                            .offset(x: cos(angle) * frame.spark, y: sin(angle) * frame.spark)
                            .opacity(frame.sparkOpacity)
                    }
                }
                .allowsHitTesting(false)
            } keyframes: { _ in
                let active = showUnlocked && !reduceMotion
                KeyframeTrack(\.ring) {
                    MoveKeyframe(0.9)
                    CubicKeyframe(1.55, duration: 0.5)
                }
                KeyframeTrack(\.ringOpacity) {
                    MoveKeyframe(active ? 0.9 : 0)
                    CubicKeyframe(0, duration: 0.5)
                }
                KeyframeTrack(\.spark) {
                    MoveKeyframe(size * 0.35)
                    CubicKeyframe(size * 0.75, duration: 0.45)
                }
                KeyframeTrack(\.sparkOpacity) {
                    MoveKeyframe(active ? 1 : 0)
                    CubicKeyframe(0, duration: 0.45)
                }
            }
    }

    private struct BurstFrame {
        var ring = 1.0
        var ringOpacity = 0.0
        var spark = 0.0
        var sparkOpacity = 0.0
    }
}

/// Welche freigeschalteten Abzeichen schon einmal gezeigt (geschmiedet) wurden. Neu verdiente werden beim
/// nächsten Öffnen von „Erfolge“ einmal geschmiedet. In UserDefaults statt SwiftData, damit keine
/// Datenbank-Migration nötig ist (UserDefaults steht schon im Privacy Manifest).
enum BadgeSeen {
    private static let key = "seenBadgeIDs"

    static var ids: Set<String> {
        Set(UserDefaults.standard.stringArray(forKey: key) ?? [])
    }

    static func markSeen<S: Sequence>(_ new: S) where S.Element == String {
        var all = ids
        all.formUnion(new)
        UserDefaults.standard.set(all.sorted(), forKey: key)
    }
}
