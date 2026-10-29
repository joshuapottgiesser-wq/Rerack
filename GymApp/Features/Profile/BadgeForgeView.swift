//
//  BadgeForgeView.swift
//
//  „X Abzeichen geschmiedet“ nach dem Strong-Import (Joshi, 29.10.2026): Wer wechselt, soll belohnt
//  werden und nicht bei null anfangen. Die neu verdienten Abzeichen liegen erst grau als Rohlinge da und
//  werden dann nacheinander geschmiedet: kurzes Aufglühen, leichtes Federn auf volle Größe, ein Ring läuft
//  nach außen, die Zahl oben zählt mit.
//
//  Bewegung nach Emil Kowalskis Regeln (Skill `animate`): seltener, einmaliger Moment, also Platz für
//  Freude. Werte aus `Motion`: Versatz 80 ms, Feder 0,5 s mit wenig Nachschwingen, Rohlinge starten bei
//  94 % statt bei 0. Antippen neben der Karte überspringt. „Bewegung reduzieren“: nur der Farbwechsel,
//  kein Federn, kein Ring, kein Aufglühen.
//

import SwiftUI

struct BadgeForgeView: View {
    let badges: [AwardBadge]
    var onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    @State private var forged = 0
    @State private var task: Task<Void, Never>?

    private var done: Bool { forged >= badges.count }

    var body: some View {
        ZStack {
            Color.black.opacity(shown ? 0.65 : 0)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { skip() }
                .accessibilityHidden(true)

            VStack(spacing: 18) {
                header

                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 14) {
                        ForEach(Array(badges.enumerated()), id: \.element.id) { index, badge in
                            ForgeTile(badge: badge, isForged: index < forged, reduceMotion: reduceMotion)
                        }
                    }
                    .padding(.vertical, 8)
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(maxHeight: 340)

                Text(L("Verdient mit deinen Trainings aus Strong.", "Earned with your workouts from Strong."))
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                Button(L("Weiter", "Continue")) {
                    task?.cancel()
                    onContinue()
                }
                .buttonStyle(ChunkyButtonStyle())
            }
            .padding(24)
            .frame(maxWidth: 380)
            .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Theme.solid))
            .padding(.horizontal, 20)
            .opacity(shown ? 1 : 0)
            .scaleEffect(shown || reduceMotion ? 1 : 0.96)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
        }
        .onAppear(perform: start)
        .onDisappear { task?.cancel() }
    }

    private var header: some View {
        VStack(spacing: 4) {
            Text(L("Dein Verlauf ist da", "Your history is here"))
                .font(.system(size: 13, weight: .heavy))
                .tracking(0.8)
                .textCase(.uppercase)
                .foregroundStyle(Theme.ember)
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("\(forged)")
                    .font(AppFont.number(56))
                    .monospacedDigit()
                    .foregroundStyle(Theme.fg)
                    .contentTransition(.numericText(value: Double(forged)))
                Text(L("Abzeichen\ngeschmiedet", "badges\nforged"))
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundStyle(Theme.fg)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("\(badges.count) Abzeichen geschmiedet", "\(badges.count) badges forged"))
    }

    // MARK: Ablauf

    private func start() {
        withAnimation(Motion.easeOut(0.3)) { shown = true }
        task = Task { @MainActor in
            // Kurz die grauen Rohlinge zeigen, sonst sieht man das Schmieden nicht.
            try? await Task.sleep(for: .milliseconds(450))
            for index in badges.indices {
                if Task.isCancelled { return }
                // Bei vielen Abzeichen nicht bei jedem vibrieren, sonst wird es ein Brummen.
                if index < 8 { Haptics.tap() }
                withAnimation(reduceMotion ? Motion.easeOut(0.2) : Motion.alive) {
                    forged = index + 1
                }
                try? await Task.sleep(for: .seconds(Motion.stagger))
            }
            if !Task.isCancelled { Haptics.success() }
        }
    }

    /// Antippen neben der Karte: alle sofort fertig.
    private func skip() {
        guard !done else { return }
        task?.cancel()
        withAnimation(Motion.easeOut(0.2)) { forged = badges.count }
        Haptics.success()
    }
}

/// Ein Abzeichen im Schmiede-Moment: grauer Rohling, dann geschmiedet.
private struct ForgeTile: View {
    let badge: AwardBadge
    let isForged: Bool
    let reduceMotion: Bool

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(isForged ? Theme.emberSoft : Theme.track)
                Image(systemName: badge.symbol)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(isForged ? Theme.ember : Theme.muted.opacity(0.5))
            }
            .frame(width: 56, height: 56)
            // Kurzes Aufglühen beim Schmieden, endet wieder bei normaler Helligkeit.
            .keyframeAnimator(initialValue: 0.0, trigger: isForged) { view, glow in
                view.brightness(glow)
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(reduceMotion ? 0 : 0.45, duration: 0.1)
                    CubicKeyframe(0, duration: 0.4)
                }
            }
            .background { ring }
            .scaleEffect(isForged || reduceMotion ? 1 : 0.94)

            Text(badge.title)
                .font(.system(size: 13, weight: .heavy))
                .foregroundStyle(isForged ? Theme.fg : Theme.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(badge.detail)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    /// Ring, der beim Schmieden nach außen läuft und verblasst. Unsichtbar davor und danach.
    private var ring: some View {
        Circle()
            .stroke(Theme.ember, lineWidth: 2.5)
            .keyframeAnimator(initialValue: RingFrame(), trigger: isForged) { view, frame in
                view
                    .scaleEffect(frame.scale)
                    .opacity(frame.opacity)
            } keyframes: { _ in
                KeyframeTrack(\.scale) {
                    MoveKeyframe(0.9)
                    CubicKeyframe(1.6, duration: 0.5)
                }
                KeyframeTrack(\.opacity) {
                    MoveKeyframe(reduceMotion ? 0 : 0.9)
                    CubicKeyframe(0, duration: 0.5)
                }
            }
    }

    private struct RingFrame {
        var scale = 1.0
        var opacity = 0.0
    }
}
