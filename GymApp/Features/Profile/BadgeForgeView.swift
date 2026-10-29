//
//  BadgeForgeView.swift
//
//  „X Abzeichen geschmiedet“ nach dem Strong-Import (Joshi, 29.10.2026): Wer wechselt, soll belohnt
//  Die Abzeichen selbst zeichnet `BadgeTile` (Grafik und Schmiede-Effekt wie in „Erfolge“).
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
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: 3), spacing: 16) {
                        ForEach(Array(badges.enumerated()), id: \.element.id) { index, badge in
                            // Ohne Dauer-Bewegung und Fortschritt: Hier zählt nur das Schmieden.
                            BadgeTile(badge: badge, showUnlocked: index < forged, size: 72, live: false, showsProgress: false)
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
