//
//  TogetherViews.swift
//
//  Bausteine von Train Together: Zeile zum Einladen, Partner-Leiste, Optionen, Karte für Abschluss und Verlauf
//  und die unsichtbare Ansicht, die Änderungen am Training an `TogetherService` meldet.
//  Partner-Leiste und Abgleich sind eigene Ansichten, damit das Lift-Fenster nicht bei jeder Nachricht neu zeichnet.
//

import SwiftData
import SwiftUI

/// Meldet Änderungen am Training an `TogetherService`. Ohne Sitzung liest sie nichts und zeichnet nie neu.
struct TogetherSync: View {
    let workout: Workout

    var body: some View {
        let service = TogetherService.shared
        let active = service.isInSession
        let plan: [String] = active ? workout.orderedItems.map(\.name) : []
        let progress: [Int] = active ? workout.orderedItems.flatMap { [$0.doneSets.count, $0.sets.count] } : []

        Color.clear
            .accessibilityHidden(true)
            .onChange(of: plan) { service.localPlanChanged() }
            .onChange(of: progress) { service.localProgressChanged() }
            .onAppear {
                // Das Fenster war minimiert oder die Sitzung kam gerade erst an.
                service.localPlanChanged()
                service.localProgressChanged()
            }
    }
}

/// Einladen aus der Trainings-Übersicht. Solange diese Zeile sichtbar ist, geht laut Apple auch
/// iPhones aneinanderhalten (SharePlay über AirDrop).
struct TogetherInviteRow: View {
    /// Gespeicherter Name des Trainings.
    let title: String
    @State private var showOptions = false

    var body: some View {
        HStack(spacing: 8) {
            ShareLink(item: TrainTogetherActivity(title: title),
                      preview: SharePreview(L("Zusammen trainieren", "Train together"))) {
                HStack(spacing: 12) {
                    Image(systemName: "shareplay")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Theme.data)
                        .frame(width: 40, height: 40)
                        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Theme.dataSoft))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(L("Zusammen trainieren", "Train together"))
                            .font(.system(size: 15, weight: .heavy))
                            .foregroundStyle(Theme.fg)
                        Text(L("Einladen oder iPhones aneinanderhalten", "Invite or hold iPhones together"))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            TogetherOptionsButton(showOptions: $showOptions)
        }
        .glassCard(radius: 22, padding: 12)
        .sheet(isPresented: $showOptions) {
            TogetherOptionsSheet()
        }
    }
}

private struct TogetherOptionsButton: View {
    @Binding var showOptions: Bool

    var body: some View {
        Button {
            showOptions = true
        } label: {
            Image(systemName: "slider.horizontal.3")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Theme.fg)
                .frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.track))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("Optionen für Zusammen trainieren", "Train together options"))
    }
}

/// Name, „Gewichte zeigen“ und Sitzung verlassen.
struct TogetherOptionsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(TogetherService.nameKey) private var name = ""
    @AppStorage(TogetherService.showWeightsKey) private var showWeights = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(L("Dein Name", "Your name"), text: $name)
                        .textInputAutocapitalization(.words)
                        .submitLabel(.done)
                } footer: {
                    Text(L("Sehen nur die Leute in deiner Sitzung.", "Only people in your session see it."))
                }
                Section {
                    Toggle(L("Gewichte zeigen", "Show weights"), isOn: $showWeights)
                        .tint(Theme.ember)
                } footer: {
                    Text(L("Zeigt deinen letzten Satz, z. B. 80 kg × 8. Sonst sehen die anderen nur Übung und Satz.",
                           "Shows your last set, e.g. 80 kg × 8. Otherwise others only see exercise and set."))
                }
                if TogetherService.shared.isInSession {
                    Section {
                        Button(L("Sitzung verlassen", "Leave session"), role: .destructive) {
                            TogetherService.shared.leave()
                            dismiss()
                        }
                    } footer: {
                        Text(L("Dein Training läuft allein weiter.", "Your workout keeps running on its own."))
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle(L("Zusammen trainieren", "Train together"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "checkmark")
                            .fontWeight(.heavy)
                    }
                    .tint(Theme.ember)
                    .accessibilityLabel(L("Fertig", "Done"))
                }
            }
            .onChange(of: name) { _, new in
                if new.count > TogetherService.maxNameLength {
                    name = String(new.prefix(TogetherService.maxNameLength))
                }
                TogetherService.shared.settingsChanged()
            }
            .onChange(of: showWeights) {
                TogetherService.shared.settingsChanged()
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// Wo die anderen gerade sind. Ohne Sitzung und ohne Partner bleibt die Leiste leer.
struct TogetherPartnerBar: View {
    @State private var showOptions = false

    var body: some View {
        let service = TogetherService.shared
        if service.connection != .off {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "shareplay")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Theme.data)
                        .accessibilityHidden(true)
                    Text(headline(service))
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    TogetherOptionsButton(showOptions: $showOptions)
                }
                ForEach(service.partners) { partner in
                    TogetherPartnerRow(partner: partner)
                }
                if let name = service.turnFrom {
                    Label(L("\(name) ist fertig, du bist dran", "\(name) is done, your turn"), systemImage: "hand.wave.fill")
                        .font(.system(size: 14, weight: .heavy))
                        .foregroundStyle(Theme.onAccent)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.ember))
                        .transition(.opacity)
                }
            }
            .glassCard(radius: 20, padding: 12)
            .animation(.snappy, value: service.turnFrom)
            .sheet(isPresented: $showOptions) {
                TogetherOptionsSheet()
            }
        }
    }

    private func headline(_ service: TogetherService) -> String {
        switch service.connection {
        case .ended:
            return L("Verbindung beendet. Du trainierst normal weiter.", "Connection ended. Your workout keeps running.")
        case .waiting:
            return L("Verbinden … Du kannst schon loslegen.", "Connecting … You can already start.")
        default:
            return service.partners.contains(where: \.connected)
                ? L("Ihr trainiert zusammen", "Training together")
                : L("Warte auf die anderen", "Waiting for the others")
        }
    }
}

private struct TogetherPartnerRow: View {
    let partner: TogetherPartner

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(partner.name)
                .font(.system(size: 14, weight: .heavy))
                .foregroundStyle(Theme.fg)
                .lineLimit(1)
            Text(detail)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.muted)
                .lineLimit(2)
            Spacer(minLength: 4)
            if let end = partner.status?.restEnd, partner.connected {
                TimelineView(.periodic(from: .now, by: 1)) { timeline in
                    let remaining = end.timeIntervalSince(timeline.date)
                    if remaining > 0 {
                        Text(L("Pause ", "Rest ") + Fmt.duration(remaining.rounded(.up)))
                            .font(.system(size: 12, weight: .heavy))
                            .foregroundStyle(Theme.data)
                            .monospacedDigit()
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var detail: String {
        guard let status = partner.status else {
            return partner.connected ? L("verbindet …", "connecting …") : L("nicht verbunden", "disconnected")
        }
        if status.finished {
            return L("fertig · \(status.totalDoneSets) Sätze", "done · \(status.totalDoneSets) sets")
        }
        guard partner.connected else { return L("nicht verbunden", "disconnected") }
        guard let exercise = status.exercise else { return L("in der Übersicht", "in the overview") }
        var text = Names.show(exercise) + " · " + L("Satz \(min(status.doneSets + 1, status.totalSets)) von \(status.totalSets)",
                                                     "set \(min(status.doneSets + 1, status.totalSets)) of \(status.totalSets)")
        if let lastSet = status.lastSet, status.lastSetExercise == exercise {
            text += " · " + lastSet
        }
        return text
    }
}

/// „Zusammen trainiert“ im Abschluss. Liest live, damit die Zahlen des anderen noch nachkommen.
struct TogetherSummaryCard: View {
    var body: some View {
        let partners = TogetherService.shared.partners.compactMap { partner -> TogetherRecord? in
            guard let status = partner.status else { return nil }
            return TogetherRecord(name: partner.name, sets: status.totalDoneSets, records: status.records)
        }
        TogetherRecordCard(partners: partners)
    }
}

/// „Zusammen trainiert“ im Verlauf.
struct TogetherHistoryCard: View {
    let workoutStart: Date

    var body: some View {
        TogetherRecordCard(partners: TogetherStore.shared.partners(workoutStart: workoutStart))
    }
}

private struct TogetherRecordCard: View {
    let partners: [TogetherRecord]

    var body: some View {
        if !partners.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Label(L("Zusammen trainiert", "Trained together"), systemImage: "shareplay")
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(Theme.fg)
                ForEach(partners, id: \.self) { partner in
                    HStack {
                        Text(partner.name)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(Theme.fg)
                        Spacer()
                        Text(detail(partner))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(radius: 22, padding: 14)
        }
    }

    private func detail(_ partner: TogetherRecord) -> String {
        let sets = partner.sets == 1 ? L("1 Satz", "1 set") : L("\(partner.sets) Sätze", "\(partner.sets) sets")
        guard partner.records > 0 else { return sets }
        let records = partner.records == 1 ? L("1 Rekord", "1 record") : L("\(partner.records) Rekorde", "\(partner.records) records")
        return sets + " · " + records
    }
}
