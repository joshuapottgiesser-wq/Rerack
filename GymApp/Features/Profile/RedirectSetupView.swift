//
//  RedirectSetupView.swift
//
//  Einstellungen → „Instagram & Co. umleiten“ (Joshi, 28./29.10.2026). Erklärt, wie man in der
//  Kurzbefehle-App eine Automation anlegt, die ablenkende Apps während eines Trainings zurück zu Rerack
//  schickt (`TrainingSession.swift`, `RerackIntents.swift`). Rerack sieht dabei nie, welche Apps jemand nutzt.
//  Die Schritte folgen dem Ablauf, mit dem Joshi es am 29.10.2026 auf dem iPhone eingerichtet hat.
//

import SwiftUI
import UIKit

struct RedirectSetupView: View {
    var body: some View {
        ZStack {
            GlowBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(L("Während eines Trainings schickt dich Rerack von Instagram, TikTok & Co. direkt zurück ins Training. Das läuft über eine Automation in der Kurzbefehle-App, ist freiwillig und lässt sich jederzeit abschalten.",
                           "During a workout, Rerack sends you from Instagram, TikTok & co. straight back to your workout. This runs through an automation in the Shortcuts app, is optional and can be turned off anytime."))
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 4)

                    SectionTitle(title: L("Einmal einrichten", "Set up once"))
                        .padding(.top, 6)

                    VStack(alignment: .leading, spacing: 10) {
                        step(1, L("Kurzbefehle-App → Automation → neu → nach „App“ suchen → Instagram wählen. Über das „+“ im Feld fügst du weitere Apps hinzu, z. B. TikTok oder YouTube.",
                                  "Shortcuts app → Automation → new → search “App” → pick Instagram. Use the “+” in the field to add more apps, e.g. TikTok or YouTube."))
                        step(2, L("Nach „Is a Rerack Workout Running?“ suchen und hinzufügen.",
                                  "Search for “Is a Rerack Workout Running?” and add it."))
                        step(3, L("Nach „Wenn“ suchen und hinzufügen. Als Bedingung „Is a Rerack Workout Running?“ … „Ja“ wählen.",
                                  "Search for “If” and add it. Set the condition to “Is a Rerack Workout Running?” … “Yes”."))
                        step(4, L("„Return to Rerack Workout“ hinzufügen und direkt unter „Wenn“ ziehen. Fertig.",
                                  "Add “Return to Rerack Workout” and drag it right below “If”. Done."))

                        Button {
                            if let url = URL(string: "shortcuts://") {
                                UIApplication.shared.open(url)
                            }
                        } label: {
                            Label(L("Kurzbefehle öffnen", "Open Shortcuts"), systemImage: "arrow.up.forward.app")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(Theme.fg)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.track))
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 4)
                    }
                    .glassCard(padding: 16)

                    Text(L("Zum Testen ein Training starten und Instagram öffnen. Die App blitzt kurz auf, dann bist du wieder im Training. Ohne laufendes Training (oder nach mehr als 4 Stunden) öffnet Instagram ganz normal.",
                           "To test, start a workout and open Instagram. The app flashes briefly, then you're back in your workout. Without a running workout (or after more than 4 hours) Instagram opens normally."))
                        .font(AppFont.label)
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 4)

                    Text(L("Rerack sieht nicht, welche Apps du nutzt. Die Automation läuft nur in iOS auf deinem iPhone.",
                           "Rerack can't see which apps you use. The automation runs only in iOS on your iPhone."))
                        .font(AppFont.label)
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 4)
                }
                .padding(16)
            }
        }
        .navigationTitle(L("Instagram & Co. umleiten", "Redirect Instagram & co."))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func step(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(number)")
                .font(.system(size: 13, weight: .heavy))
                .foregroundStyle(Theme.ember)
                .frame(width: 24, height: 24)
                .background(Circle().fill(Theme.emberSoft))
                .accessibilityHidden(true)
            Text(text)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.fg)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
