//
//  CommunityTeaserView.swift
//
//  Tab „Community“ als Vorschau für den Freundetest über TestFlight (Joshi, 27.10.2026).
//  Zeigt nur, was geplant ist. Es gibt hier noch keine Funktion und keine Knöpfe, die so tun,
//  als ginge schon etwas. Ob der Tab sichtbar ist, steuert `FeatureFlags.communityTeaser`.
//  Vor dem App-Store-Start ausschalten oder durch die echte Community ersetzen: Apple lehnt
//  Platzhalter-Funktionen im App Store gern ab.
//

import SwiftUI

/// Vorschau auf Train Together, Crews und Challenges. Reine Anzeige, keine Daten.
struct CommunityTeaserView: View {
    var body: some View {
        NavigationStack {
            ZStack {
                GlowBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("Community")
                                .font(AppFont.title(32))
                                .foregroundStyle(Theme.fg)
                            Text(L("Bald", "Soon"))
                                .font(AppFont.label)
                                // Hell: dunkles Orange, dunkel: helles Orange, damit es auf der Tönung lesbar bleibt.
                                .foregroundStyle(Color.adaptive(UIColor(hex: 0xB53A0C), UIColor(hex: 0xFF6A2E)))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Theme.emberSoft, in: Capsule())
                            Spacer()
                            SettingsButton()
                        }

                        Text(L("Hier entsteht der Teil der App, in dem du mit anderen trainierst. Das ist geplant:",
                               "This is where you will train with others. Here is what is planned:"))
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 4)

                        feature(icon: "figure.strengthtraining.traditional",
                                color: Theme.ember, soft: Theme.emberSoft,
                                title: L("Zusammen trainieren", "Train together"),
                                text: L("Ein Trainingsplan für euch beide. Die Übungen sind verbunden, jeder trackt seine eigenen Sätze und sieht, wo der andere gerade ist.",
                                        "One plan for both of you. Exercises stay in sync, everyone tracks their own sets and sees where the other one is."))

                        feature(icon: "person.3.fill",
                                color: Theme.violet, soft: Theme.violetSoft,
                                title: L("Crews mit Freunden", "Crews with friends"),
                                text: L("Kleine Gruppen per Einladung. Ihr seht, wer sein Wochenziel geschafft hat, und stellt euch gegenseitig Challenges. Pausen zählen nicht als Versagen.",
                                        "Small invite-only groups. See who hit their weekly goal and set challenges for each other. Breaks never count as failure."))

                        feature(icon: "flag.checkered",
                                color: Theme.teal, soft: Theme.tealSoft,
                                title: L("Challenges für alle", "Challenges for everyone"),
                                text: L("Zeitlich begrenzte Challenges, bei denen alle mitmachen können, mit einem Abzeichen, das dir bleibt.",
                                        "Time-limited challenges anyone can join, with a badge you keep forever."))

                        Text(L("Was wünschst du dir davon am meisten? Schreib es uns über das TestFlight-Feedback.",
                               "What would you like most? Tell us through TestFlight feedback."))
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 4)
                            .padding(.top, 4)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
                .tabContentEntrance()
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    /// Eine geplante Funktion als Karte: Symbol, Titel, kurzer Text.
    private func feature(icon: String, color: Color, soft: Color, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 44, height: 44)
                .background(soft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 16, weight: .heavy))
                    .foregroundStyle(Theme.fg)
                Text(text)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .glassCard(padding: 16)
        .accessibilityElement(children: .combine)
    }
}
