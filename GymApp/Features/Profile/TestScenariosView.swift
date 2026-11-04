//
//  TestScenariosView.swift
//
//  Nur in Debug-Builds: Liste der Testszenarien zum Ausprobieren von XP, Streak und Comeback.
//  Die Daten baut `ScenarioBuilder` in `TestScenarios.swift`.
//

import SwiftUI
import SwiftData

#if DEBUG
/// Nur in Builds direkt aus Xcode sichtbar, nicht in TestFlight oder im App Store.
/// Ersetzt die Beispiel-Trainings durch ein Szenario, um XP, Streak und Comeback auszuprobieren.
struct TestScenariosView: View {
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<Workout> { !$0.isDemo && $0.finishedAt != nil }) private var ownWorkouts: [Workout]
    @AppStorage("weeklyGoal") private var weeklyGoal = 3

    @State private var pending: TestScenario?
    @State private var applying: TestScenario?
    @State private var applied: TestScenario?
    /// Vorschau des Abzeichen-Pop-ups aus dem Abschluss (`BadgeUnlockView`), ohne ein Training abzuschließen.
    @State private var showBadgePreview = false

    var body: some View {
        ZStack {
            GlowBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(L("Ein Szenario ersetzt alle Beispiel-Trainings. Deine eigenen Trainings bleiben erhalten. Danach siehst du das Ergebnis direkt im Tab „Heute“.",
                           "A scenario replaces all sample workouts. Your own workouts stay. You see the result right away on the “Today” tab."))
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)

                    if !ownWorkouts.isEmpty {
                        notice(L("Du hast \(ownWorkouts.count) eigene Trainings. Sie mischen sich mit dem Szenario, XP und Comeback zeigen dann nicht genau den beschriebenen Fall.",
                                 "You have \(ownWorkouts.count) own workouts. They mix with the scenario, so XP and comeback won't show exactly the described case."))
                    }
                    if weeklyGoal != 3 {
                        notice(L("Die Szenarien sind auf Wochenziel 3 ausgelegt. Dein Wochenziel ist \(weeklyGoal).",
                                 "The scenarios are built for a weekly goal of 3. Yours is \(weeklyGoal)."))
                    }

                    VStack(spacing: 0) {
                        ForEach(TestScenario.allCases) { scenario in
                            row(scenario)
                            if scenario != TestScenario.allCases.last {
                                Divider()
                            }
                        }
                    }
                    .glassCard(padding: 6)

                    Button {
                        Haptics.tap()
                        var transaction = Transaction()
                        transaction.disablesAnimations = true
                        withTransaction(transaction) { showBadgePreview = true }
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(L("Abzeichen-Pop-up ansehen", "Preview badge pop-up"))
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(Theme.fg)
                            Text(L("Zeigt das Pop-up aus dem Abschluss mit zwei Beispiel-Abzeichen. Ändert nichts an deinen Abzeichen.",
                                   "Shows the pop-up from the workout summary with two sample badges. Doesn't change your badges."))
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Theme.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .glassCard(padding: 6)

                    if let applied {
                        Label(L("„\(applied.title)“ ist aktiv.", "“\(applied.title)” is active."), systemImage: "checkmark.circle.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(Theme.good)
                    }
                }
                .padding(16)
            }
        }
        // Wie im Abschluss: eigenes Einblenden, deshalb ohne System-Animation und mit klarem Hintergrund.
        .fullScreenCover(isPresented: $showBadgePreview) {
            BadgeUnlockView(badges: Self.sampleBadges, marksSeen: false) {
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { showBadgePreview = false }
            }
            .presentationBackground(.clear)
        }
        .navigationTitle(L("Testszenarien", "Test scenarios"))
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            L("Beispieldaten ersetzen?", "Replace sample data?"),
            isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
            titleVisibility: .visible,
            presenting: pending
        ) { scenario in
            Button(L("„\(scenario.title)“ laden", "Load “\(scenario.title)”")) { run(scenario) }
            Button(L("Abbrechen", "Cancel"), role: .cancel) {}
        } message: { _ in
            Text(L("Alle Beispiel-Trainings werden ersetzt. Deine eigenen Trainings bleiben.",
                   "All sample workouts will be replaced. Your own workouts stay."))
        }
    }

    private func row(_ scenario: TestScenario) -> some View {
        Button {
            Haptics.tap()
            pending = scenario
        } label: {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(scenario.title)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Theme.fg)
                    Text(scenario.detail)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                if applying == scenario {
                    ProgressView()
                } else if applied == scenario {
                    Image(systemName: "checkmark")
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundStyle(Theme.ember)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 12)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(applying != nil)
        .accessibilityAddTraits(applied == scenario ? [.isSelected] : [])
    }

    /// Zwei Beispiel-Abzeichen mit echten Bildern (`badge-train25`, `badge-streak8`).
    private static var sampleBadges: [AwardBadge] {
        [
            AwardBadge(id: "train25", title: L("Dranbleiber", "Regular"), detail: L("25 Trainings", "25 workouts"),
                       material: .bronze, motif: .tally(groups: 1), label: "25", unlocked: true, progress: 1, progressText: ""),
            AwardBadge(id: "streak8", title: L("Funke", "Spark"), detail: L("8 Wochen Serie", "8-week streak"),
                       material: .bronze, motif: .flame(scale: 1), label: L("8 WOCHEN", "8 WEEKS"), unlocked: true, progress: 1, progressText: "")
        ]
    }

    private func notice(_ text: String) -> some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Theme.goldInk)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.goldSoft))
    }

    private func run(_ scenario: TestScenario) {
        applying = scenario
        Task { @MainActor in
            // Einen Frame Zeit geben, damit die Ladeanzeige erscheint, bevor die Daten entstehen.
            try? await Task.sleep(nanoseconds: 50_000_000)
            ScenarioBuilder.apply(scenario, context: context)
            applying = nil
            applied = scenario
            Haptics.success()
        }
    }
}
#endif
