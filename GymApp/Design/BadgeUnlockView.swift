//
//  BadgeUnlockView.swift
//
//  Pop-up „Abzeichen freigeschaltet“ im Abschluss nach dem Training (Joshi, 04.11.2026: „Animation bei
//  Freischaltung von Badges“, Variante A auf dem Design-Canvas, Reihe „Abzeichen freischalten“).
//  Ablauf: Hintergrund dunkelt ab (200 ms), die Karte wächst von 96 % auf volle Größe (250 ms). Das Abzeichen
//  liegt kurz grau da und wird dann geschmiedet wie in „Erfolge“ (`ForgingBadgeArt`: Aufglühen, Feder, Ring
//  und Funken), dazu ein kräftiger Tipp wie ein Hammerschlag (`Haptics.medium`, das XP-Hochzählen davor endet
//  schon mit `Haptics.success`). Die Texte folgen mit 80 ms Versatz.
//  Mehrere Abzeichen kommen nacheinander („1 von 2“). Antippen irgendwo zeigt sofort das nächste bzw.
//  schließt, nichts blockiert das Weiterkommen.
//  Bewegung nach Emil Kowalskis Skill `animate`: seltener Moment, also Platz für Freude; Werte aus `Motion`,
//  Start bei 96 % statt bei 0, Ease-out. „Bewegung reduzieren“: nur Einblenden, kein Federn, kein Ring,
//  kein Aufglühen, kein Versatz.
//  Als gesehen gemerkt (`BadgeSeen`) wird jedes Abzeichen erst, wenn es hier erscheint. Wer vorher den
//  Abschluss schließt, bekommt es beim nächsten Öffnen von „Erfolge“ geschmiedet.
//

import SwiftUI

struct BadgeUnlockView: View {
    /// Neu freigeschaltete Abzeichen, mindestens eins.
    let badges: [AwardBadge]
    /// Aus nur in der Vorschau unter Testszenarien, damit sie echte Abzeichen nicht als gesehen markiert.
    var marksSeen = true
    var onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var index = 0
    @State private var shown = false
    @State private var forged = false
    @State private var textShown = false
    @State private var task: Task<Void, Never>?

    private var badge: AwardBadge { badges[min(index, badges.count - 1)] }
    private var isLast: Bool { index >= badges.count - 1 }

    var body: some View {
        ZStack {
            Color.black.opacity(shown ? 0.65 : 0)
                .ignoresSafeArea()

            card
                .opacity(shown ? 1 : 0)
                .scaleEffect(shown || reduceMotion ? 1 : 0.96)
        }
        // Antippen irgendwo, auch auf der Karte: weiter bzw. schließen.
        .contentShape(Rectangle())
        .onTapGesture(perform: advance)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isModal)
        .accessibilityLabel(L("Abzeichen freigeschaltet: \(badge.title)", "Badge unlocked: \(badge.title)"))
        .accessibilityValue("\(badge.detail), \(badge.materialLabel)" + (badges.count > 1 ? ", " + counterText : ""))
        .accessibilityHint(isLast ? L("Doppeltippen zum Schließen", "Double-tap to close")
                                  : L("Doppeltippen für das nächste Abzeichen", "Double-tap for the next badge"))
        .accessibilityAction(.default) { advance() }
        .accessibilityAction(.escape) { close() }
        .onAppear(perform: start)
        .onDisappear { task?.cancel() }
    }

    private var counterText: String {
        L("\(index + 1) von \(badges.count)", "\(index + 1) of \(badges.count)")
    }

    private var card: some View {
        VStack(spacing: 6) {
            ForgingBadgeArt(badge: badge, showUnlocked: forged, size: 150, live: forged, showsLock: false)
                .padding(.bottom, 16)

            Text(L("Abzeichen freigeschaltet", "Badge unlocked"))
                .font(.system(size: 13, weight: .heavy))
                .tracking(0.8)
                .textCase(.uppercase)
                .foregroundStyle(Theme.ember)
                .modifier(Stagger(shown: textShown, step: 0, reduceMotion: reduceMotion))
            Text(badge.title)
                .font(AppFont.title(30))
                .foregroundStyle(Theme.fg)
                .multilineTextAlignment(.center)
                .modifier(Stagger(shown: textShown, step: 1, reduceMotion: reduceMotion))
            Text("\(badge.detail) · \(badge.materialLabel)")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .modifier(Stagger(shown: textShown, step: 2, reduceMotion: reduceMotion))
            Text(hintText)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .padding(.top, 14)
                .modifier(Stagger(shown: textShown, step: 3, reduceMotion: reduceMotion))
        }
        .padding(.horizontal, 24)
        .padding(.top, 26)
        .padding(.bottom, 22)
        .frame(maxWidth: 360)
        .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Theme.solid))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Theme.trackStrong, lineWidth: 1))
        .padding(.horizontal, 20)
    }

    private var hintText: String {
        let action = isLast ? L("Antippen zum Schließen", "Tap to close") : L("Antippen für das nächste", "Tap for the next one")
        return badges.count > 1 ? "\(action) · \(counterText)" : action
    }

    // MARK: Ablauf

    private func start() {
        withAnimation(Motion.easeOut(reduceMotion ? 0.2 : 0.25)) { shown = true }
        forge()
    }

    /// Das aktuelle Abzeichen schmieden: kurz grau zeigen, dann Aufglühen mit Feder, danach die Texte.
    private func forge() {
        if marksSeen { BadgeSeen.markSeen([badge.id]) }
        task?.cancel()
        if reduceMotion {
            withAnimation(Motion.easeOut(0.2)) {
                forged = true
                textShown = true
            }
            Haptics.medium()
            return
        }
        task = Task { @MainActor in
            // Kurz den grauen Rohling zeigen, sonst sieht man das Schmieden nicht.
            try? await Task.sleep(for: .milliseconds(400))
            if Task.isCancelled { return }
            Haptics.medium()
            withAnimation(Motion.alive) { forged = true }
            try? await Task.sleep(for: .milliseconds(200))
            if Task.isCancelled { return }
            textShown = true
        }
    }

    /// Nächstes Abzeichen oder schließen. Wirkt sofort, auch mitten im Schmieden.
    private func advance() {
        guard !isLast else {
            close()
            return
        }
        task?.cancel()
        Haptics.tap()
        // Ohne Animation zurück auf den grauen Rohling, dann neu schmieden.
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            index += 1
            forged = false
            textShown = false
        }
        forge()
    }

    private func close() {
        task?.cancel()
        onClose()
    }

    /// Texte nacheinander einblenden (80 ms Versatz), mit „Bewegung reduzieren“ alle zusammen ohne Versatz.
    private struct Stagger: ViewModifier {
        let shown: Bool
        let step: Int
        let reduceMotion: Bool

        func body(content: Content) -> some View {
            content
                .opacity(shown ? 1 : 0)
                .offset(y: shown || reduceMotion ? 0 : 8)
                .animation(shown ? Motion.easeOut(reduceMotion ? 0.2 : 0.25).delay(reduceMotion ? 0 : Double(step) * Motion.stagger) : nil,
                           value: shown)
        }
    }
}
