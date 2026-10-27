//
//  CardioCard.swift
//
//  Cardio im Trainingsfenster (Joshi, 27.10.2026): Art wählen, Timer starten, pausieren, beenden.
//  Die Einheit landet als Cardio-Eintrag in `ActivityStore` und zählt für die Cardio-Quest.
//  Sie zählt nicht als Gym-Training und bringt keine Satz-XP.
//
//  Uhren: Was eine Apple Watch oder Garmin-Uhr aufzeichnet und nach Apple Health überträgt,
//  übernimmt die App automatisch (siehe `HealthService`). Eine eigene Watch-App oder eine direkte
//  Garmin-Anbindung gibt es nicht (Garmin nimmt seit Frühjahr 2026 keine neuen API-Anträge an).
//  Wer mit der Uhr aufzeichnet, sollte hier nicht zusätzlich den Timer laufen lassen, sonst zählt es doppelt.
//

import SwiftUI

/// Karte in der Trainings-Übersicht: laufender Cardio-Timer oder Knopf zum Starten,
/// darunter die Cardio-Einheiten, die während dieses Trainings gespeichert wurden.
struct CardioCard: View {
    /// Beginn des Gym-Trainings, um die Einheiten dieses Trainings zu zeigen.
    let workoutStart: Date

    @State private var showStart = false
    @State private var confirmDiscard = false

    private let store = ActivityStore.shared
    private let tracker = ActivityQuestTracker.shared

    private var entriesThisWorkout: [CardioEntry] {
        store.cardio(in: DateInterval(start: workoutStart, end: .distantFuture))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let running = store.runningCardio {
                runningCard(running)
            } else {
                Button {
                    Haptics.tap()
                    showStart = true
                } label: {
                    Label(L("Cardio starten", "Start cardio"), systemImage: "figure.run")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Theme.fg)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .strokeBorder(Theme.trackStrong, style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                        )
                        // Ganze Fläche antippbar, nicht nur Text und Symbol (Joshi, 27.10.2026).
                        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            ForEach(entriesThisWorkout) { entry in
                let kind = CardioKind(rawValue: entry.kind) ?? .other
                HStack(spacing: 10) {
                    Image(systemName: kind.symbol)
                        .foregroundStyle(Theme.teal)
                        .frame(width: 28)
                        .accessibilityHidden(true)
                    Text(kind.title + " · " + L("\(entry.minutes) Min.", "\(entry.minutes) min"))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.fg)
                    Spacer()
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundStyle(Theme.teal)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .accessibilityElement(children: .combine)
            }
        }
        .sheet(isPresented: $showStart) {
            CardioStartSheet()
        }
        .confirmationDialog(L("Cardio verwerfen?", "Discard cardio?"), isPresented: $confirmDiscard, titleVisibility: .visible) {
            Button(L("Verwerfen", "Discard"), role: .destructive) {
                store.discardCardio()
            }
            Button(L("Abbrechen", "Cancel"), role: .cancel) {}
        } message: {
            Text(L("Die Zeit wird nicht gespeichert.", "The time will not be saved."))
        }
    }

    private func runningCard(_ running: RunningCardio) -> some View {
        let kind = CardioKind(rawValue: running.kind) ?? .other
        let paused = running.pausedAt != nil
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: kind.symbol)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Theme.teal)
                    .frame(width: 44, height: 44)
                    .background(Theme.tealSoft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text(kind.title)
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundStyle(Theme.fg)
                    Text(paused ? L("Pausiert", "Paused") : L("Läuft", "Running"))
                        .font(AppFont.label)
                        .foregroundStyle(paused ? Theme.goldInk : Theme.teal)
                }
                Spacer()
                // Läuft über Datumswerte, deshalb stimmt die Zeit auch nach Minimieren oder Neustart.
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(Fmt.duration(running.elapsed(at: context.date)))
                        .font(AppFont.number(30))
                        .monospacedDigit()
                        .foregroundStyle(Theme.fg)
                }
                .accessibilityLabel(L("Cardio-Zeit", "Cardio time"))
            }

            HStack(spacing: 8) {
                Button {
                    Haptics.tap()
                    if paused { store.resumeCardio() } else { store.pauseCardio() }
                } label: {
                    Label(paused ? L("Weiter", "Resume") : L("Pause", "Pause"),
                          systemImage: paused ? "play.fill" : "pause.fill")
                        .font(.system(size: 15, weight: .bold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .tint(Theme.teal)

                Button {
                    Haptics.success()
                    store.finishCardio()
                    Task { await tracker.refresh() }
                } label: {
                    Label(L("Beenden", "Finish"), systemImage: "stop.fill")
                        .font(.system(size: 15, weight: .bold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.teal)

                Button {
                    confirmDiscard = true
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.bordered)
                .tint(Theme.muted)
                .accessibilityLabel(L("Cardio verwerfen", "Discard cardio"))
            }
        }
        .glassCard(padding: 16)
    }
}

/// Art wählen und Cardio-Timer starten. Erklärt, wie Apple Watch und Garmin dazukommen.
struct CardioStartSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var kind: CardioKind = .running
    @State private var showManual = false

    private let store = ActivityStore.shared
    private let tracker = ActivityQuestTracker.shared

    var body: some View {
        NavigationStack {
            ZStack {
                GlowBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionTitle(title: L("Was machst du?", "What are you doing?"))
                        FlowLayout(spacing: 8) {
                            ForEach(CardioKind.allCases) { option in
                                FilterChip(title: option.title, selected: kind == option, selectedFill: Theme.teal) {
                                    Haptics.tap()
                                    kind = option
                                }
                            }
                        }

                        watchInfo
                            .padding(.top, 8)

                        Button {
                            showManual = true
                        } label: {
                            Text(L("Schon fertig? Nachträglich eintragen", "Already done? Log it afterwards"))
                                .font(.system(size: 14, weight: .semibold))
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .tint(Theme.teal)
                    }
                    .padding(16)
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button(L("Cardio starten", "Start cardio")) {
                    Haptics.success()
                    store.startCardio(kind: kind)
                    dismiss()
                }
                .buttonStyle(ChunkyButtonStyle())
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }
            .navigationTitle(L("Cardio", "Cardio"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Abbrechen", "Cancel")) { dismiss() }
                }
            }
            .sheet(isPresented: $showManual, onDismiss: { dismiss() }) {
                CardioLogSheet()
            }
        }
        .presentationDetents([.large])
    }

    /// Hinweis zu Uhren: Aufzeichnungen kommen über Apple Health, nicht über eine eigene Verbindung.
    private var watchInfo: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "applewatch")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Theme.violet)
                    .accessibilityHidden(true)
                Text(L("Mit Uhr unterwegs?", "Wearing a watch?"))
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(Theme.fg)
            }
            Text(L("Zeichne die Einheit direkt auf deiner Apple Watch oder Garmin-Uhr auf. Sobald sie in Apple Health ist, zählt sie hier automatisch. Den Timer dann nicht zusätzlich starten, sonst zählt sie doppelt.",
                   "Record the session on your Apple Watch or Garmin watch. Once it's in Apple Health, it counts here automatically. Don't start the timer as well, or it counts twice."))
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            Text(L("Garmin: in der Garmin-Connect-App die Verbindung zu Apple Health einschalten.",
                   "Garmin: turn on the Apple Health connection in the Garmin Connect app."))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)

            if tracker.healthAvailable && !tracker.healthConnected {
                Button {
                    Haptics.tap()
                    Task { await tracker.connectHealth() }
                } label: {
                    Label(L("Apple Health verbinden", "Connect Apple Health"), systemImage: "heart.fill")
                        .font(.system(size: 14, weight: .bold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .tint(Theme.teal)
            } else if tracker.healthConnected {
                Label(L("Apple Health ist verbunden", "Apple Health is connected"), systemImage: "checkmark.circle.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.teal)
            }
        }
        .glassCard(padding: 16)
    }
}
