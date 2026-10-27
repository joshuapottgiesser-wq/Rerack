//
//  BadgePopView.swift
//
//  Großes Abzeichen, das aufploppt (Joshi, 27.10.2026): erst im Startbildschirm für „Angekommen“,
//  später auch für andere Abzeichen und Rekorde wiederverwendbar.
//  Ablauf: dunkler Hintergrund blendet ein, das Abzeichen federt von klein auf groß und dreht sich
//  dabei gerade, ein Ring läuft nach außen und verblasst, dazu eine Erfolgs-Vibration.
//  Mit „Bewegung reduzieren“ nur Einblenden.
//

import SwiftUI

struct BadgePopView: View {
    let symbol: String
    let title: String
    let subtitle: String
    /// XP, die es dafür gab. `nil` = keine Angabe (z. B. schon früher freigeschaltet).
    var xp: Int? = nil
    var buttonTitle: String = L("Weiter", "Continue")
    var onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var popped = false
    @State private var burst = false

    var body: some View {
        ZStack {
            Color.black.opacity(popped ? 0.6 : 0)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                ZStack {
                    // Ring läuft nach außen und verblasst.
                    Circle()
                        .stroke(Theme.ember, lineWidth: 3)
                        .frame(width: 150, height: 150)
                        .scaleEffect(burst ? 1.5 : 0.8)
                        .opacity(burst ? 0 : (popped ? 0.8 : 0))
                    Circle()
                        .fill(Theme.emberSoft)
                        .frame(width: 150, height: 150)
                    Circle()
                        .strokeBorder(Theme.ember.opacity(0.5), lineWidth: 2)
                        .frame(width: 150, height: 150)
                    Image(systemName: symbol)
                        .font(.system(size: 60, weight: .bold))
                        .foregroundStyle(Theme.ember)
                        .rotationEffect(.degrees(popped || reduceMotion ? 0 : -30))
                }
                .scaleEffect(popped || reduceMotion ? 1 : 0.3)
                .accessibilityHidden(true)

                Text(L("Abzeichen freigeschaltet", "Badge unlocked"))
                    .font(.system(size: 13, weight: .heavy))
                    .tracking(0.8)
                    .textCase(.uppercase)
                    .foregroundStyle(Theme.ember)
                    .padding(.top, 6)
                Text(title)
                    .font(AppFont.title(30))
                    .foregroundStyle(Theme.fg)
                    .multilineTextAlignment(.center)
                Text(subtitle)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let xp, xp > 0 {
                    Pill(text: "+\(xp) XP", background: Theme.violetSoft)
                }

                Button(buttonTitle) {
                    onContinue()
                }
                .buttonStyle(ChunkyButtonStyle())
                .padding(.top, 8)
            }
            .padding(24)
            .frame(maxWidth: 360)
            .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Theme.solid))
            .padding(.horizontal, 20)
            .opacity(popped ? 1 : 0)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
        }
        .onAppear {
            Haptics.success()
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.5, dampingFraction: 0.6)) {
                popped = true
            }
            if !reduceMotion {
                withAnimation(.easeOut(duration: 0.9).delay(0.15)) {
                    burst = true
                }
            }
        }
    }
}
