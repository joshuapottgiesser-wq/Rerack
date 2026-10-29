//
//  FocusSetupView.swift
//
//  Einstellungen → „Fokus beim Training“ (Joshi, 28.10.2026). Erklärt und testet beide Umwege aus
//  `TrainingFocus.swift`: Fokus „Training“ per Kurzbefehl und die Umleitung von Instagram & Co.
//  über eine Automation. Rerack sieht dabei nie, welche Apps jemand nutzt.
//

import SwiftUI
import UIKit

struct FocusSetupView: View {
    @Environment(WorkoutCoordinator.self) private var coordinator
    @AppStorage(FocusShortcut.enabledKey) private var enabled = false

    var body: some View {
        ZStack {
            GlowBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(L("Weniger Ablenkung im Training, zwei getrennte Wege: Der Fokus „Training“ stellt Mitteilungen stumm. Die Umleitung schickt Instagram & Co. während des Trainings zurück zu Rerack. Beide laufen über die Kurzbefehle-App, sind freiwillig und funktionieren unabhängig voneinander.",
                           "Fewer distractions while training, two separate options: the Focus “Training” silences notifications. The redirect sends Instagram & co. back to Rerack during a workout. Both run through the Shortcuts app, are optional and work independently."))
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 4)

                    // MARK: Fokus
                    SectionTitle(title: L("Fokus „Training“", "Focus “Training”"))
                        .padding(.top, 6)

                    VStack(alignment: .leading, spacing: 0) {
                        Toggle(isOn: $enabled) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(L("Beim Training Fokus einschalten", "Turn on Focus during workouts"))
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(Theme.fg)
                                Text(L("Beim Start „\(FocusShortcut.onName)“, beim Abschluss „\(FocusShortcut.offName)“.",
                                       "Runs “\(FocusShortcut.onName)” at the start and “\(FocusShortcut.offName)” at the end."))
                                    .font(AppFont.label)
                                    .foregroundStyle(Theme.muted)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .tint(Theme.ember)
                        .padding(.vertical, 6)
                    }
                    .glassCard(padding: 14)

                    VStack(alignment: .leading, spacing: 10) {
                        Text(L("Einmal einrichten", "Set up once"))
                            .font(.system(size: 15, weight: .heavy))
                            .foregroundStyle(Theme.fg)
                        step(1, L("iOS-Einstellungen → Fokus → „+“ → Eigener Fokus mit dem Namen „Training“. Erlaube Rerack, Telefon und deine Musik-App.",
                                  "iOS Settings → Focus → “+” → Custom Focus named “Training”. Allow Rerack, Phone and your music app."))
                        if FeatureFlags.focusShortcutsLink != nil {
                            step(2, L("Füge die zwei fertigen Kurzbefehle hinzu und wähle dabei den Fokus „Training“.",
                                      "Add the two ready-made shortcuts and choose the Focus “Training” when asked."))
                        } else {
                            step(2, L("Kurzbefehle-App → „+“ → neuer Kurzbefehl „\(FocusShortcut.onName)“ mit der Aktion „Fokus“ (suchen nach „Fokus“): Training, Ein, Ende in 3 Stunden. Das Zeitlimit ist die Sicherung, falls ein Training nie abgeschlossen wird.",
                                      "Shortcuts app → “+” → new shortcut “\(FocusShortcut.onName)” with the Focus action (search “Focus”): Training, On, ending in 3 hours. The time limit is the safety net if a workout is never finished."))
                            step(3, L("Zweiter Kurzbefehl „\(FocusShortcut.offName)“ mit derselben Aktion, diesmal „Aus“. Die Namen müssen genau so lauten.",
                                      "Second shortcut “\(FocusShortcut.offName)” with the same action, set to “Off”. The names must match exactly."))
                        }
                        Text(L("Die Aktionen können je nach iOS-Version etwas anders heißen.", "Action names may differ slightly between iOS versions."))
                            .font(AppFont.label)
                            .foregroundStyle(Theme.muted)

                        HStack(spacing: 8) {
                            if let link = FeatureFlags.focusShortcutsLink {
                                actionButton(L("Kurzbefehle hinzufügen", "Add shortcuts"), systemImage: "plus") {
                                    UIApplication.shared.open(link)
                                }
                            } else {
                                actionButton(L("Kurzbefehle öffnen", "Open Shortcuts"), systemImage: "arrow.up.forward.app") {
                                    FocusShortcut.openShortcutsApp()
                                }
                            }
                        }
                    }
                    .glassCard(padding: 16)

                    // Test: Kurzbefehl wirklich starten und Rückmeldung zeigen.
                    VStack(alignment: .leading, spacing: 10) {
                        Text(L("Testen", "Test"))
                            .font(.system(size: 15, weight: .heavy))
                            .foregroundStyle(Theme.fg)
                        HStack(spacing: 8) {
                            actionButton(L("Fokus an", "Focus on"), systemImage: "moon.fill") {
                                coordinator.lastFocusCallback = nil
                                FocusShortcut.run(on: true)
                            }
                            actionButton(L("Fokus aus", "Focus off"), systemImage: "moon") {
                                coordinator.lastFocusCallback = nil
                                FocusShortcut.run(on: false)
                            }
                        }
                        if let status = statusText {
                            Label(status.text, systemImage: status.ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(status.ok ? Theme.good : Theme.ember)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Text(L("Bleibst du danach in der Kurzbefehle-App, fehlt Rerack noch die Rücksprung-Adresse. Das ist ein Fehler in der App, nicht bei dir.",
                               "If you stay in the Shortcuts app afterwards, Rerack is missing its return address. That's an app issue, not yours."))
                            .font(AppFont.label)
                            .foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .glassCard(padding: 16)

                    // MARK: Umleitung
                    SectionTitle(title: L("Instagram & Co. umleiten", "Redirect Instagram & co."))
                        .padding(.top, 6)

                    VStack(alignment: .leading, spacing: 10) {
                        // Ablauf so, wie Joshi ihn am 29.10.2026 auf dem iPhone eingerichtet hat.
                        Text(L("Funktioniert auch ohne den Fokus oben. Einmal einrichten:",
                               "Works without the Focus above. Set up once:"))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                        step(1, L("Kurzbefehle-App → Automation → neu → nach „App“ suchen → Instagram wählen. Über das „+“ im Feld fügst du weitere Apps hinzu, z. B. TikTok oder YouTube.",
                                  "Shortcuts app → Automation → new → search “App” → pick Instagram. Use the “+” in the field to add more apps, e.g. TikTok or YouTube."))
                        step(2, L("Nach „Läuft ein Rerack-Training?“ suchen und hinzufügen.",
                                  "Search for “Läuft ein Rerack-Training?” and add it."))
                        step(3, L("Nach „Wenn“ suchen und hinzufügen. Als Bedingung „Läuft ein Rerack-Training?“ … „Ja“ wählen.",
                                  "Search for “If” and add it. Set the condition to “Läuft ein Rerack-Training?” … “Yes”."))
                        step(4, L("„Zurück ins Rerack-Training“ hinzufügen und direkt unter „Wenn“ ziehen. Fertig.",
                                  "Add “Zurück ins Rerack-Training” and drag it right below “If”. Done."))
                        Text(L("Die App blitzt kurz auf, dann bist du wieder im Training. Gilt nur, solange ein Training läuft (höchstens 4 Stunden). Ausschalten kannst du die Automation jederzeit in der Kurzbefehle-App.",
                               "The app flashes briefly, then you're back in your workout. Only while a workout is running (4 hours max). You can turn the automation off anytime in the Shortcuts app."))
                            .font(AppFont.label)
                            .foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                        actionButton(L("Kurzbefehle öffnen", "Open Shortcuts"), systemImage: "arrow.up.forward.app") {
                            FocusShortcut.openShortcutsApp()
                        }
                    }
                    .glassCard(padding: 16)

                    Text(L("Rerack sieht nicht, welche Apps du nutzt. Fokus und Automation laufen nur in iOS auf deinem iPhone.",
                           "Rerack can't see which apps you use. Focus and automation run only in iOS on your iPhone."))
                        .font(AppFont.label)
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 4)
                }
                .padding(16)
            }
        }
        .navigationTitle(L("Fokus beim Training", "Focus during workouts"))
        .navigationBarTitleDisplayMode(.inline)
        .focusProblemAlert(coordinator)
    }

    /// Rückmeldung des letzten Tests.
    private var statusText: (text: String, ok: Bool)? {
        switch coordinator.lastFocusCallback {
        case .turnedOn?: return (L("Fokus an hat geklappt.", "Focus on worked."), true)
        case .turnedOff?: return (L("Fokus aus hat geklappt.", "Focus off worked."), true)
        case .cancelled?: return (L("Abgebrochen.", "Cancelled."), false)
        case .failed?: return (L("Hat nicht geklappt, siehe Hinweis.", "Didn't work, see the alert."), false)
        case nil: return nil
        }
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

    private func actionButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Theme.fg)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.track))
        }
        .buttonStyle(.plain)
    }
}
