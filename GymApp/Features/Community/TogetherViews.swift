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
    @State private var showChat = false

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
                    if service.isInSession || !service.chat.isEmpty {
                        TogetherChatButton(unread: service.unreadChat, showChat: $showChat)
                    }
                    TogetherOptionsButton(showOptions: $showOptions)
                }
                if let last = service.chat.last, !last.mine, service.unreadChat > 0 {
                    // Letzte Nachricht kurz zeigen, damit man nicht für jede den Chat öffnen muss.
                    Button {
                        showChat = true
                    } label: {
                        HStack(spacing: 6) {
                            Text(last.name)
                                .font(.system(size: 13, weight: .heavy))
                                .foregroundStyle(Theme.fg)
                            Text(last.text)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Theme.muted)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 10)
                        .frame(minHeight: 36)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.dataSoft))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L("Neue Nachricht von \(last.name): \(last.text)", "New message from \(last.name): \(last.text)"))
                    .accessibilityHint(L("Öffnet den Chat", "Opens the chat"))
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
            .sheet(isPresented: $showChat) {
                TogetherChatSheet()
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

// MARK: Chat

private struct TogetherChatButton: View {
    let unread: Int
    @Binding var showChat: Bool

    var body: some View {
        Button {
            Haptics.tap()
            showChat = true
        } label: {
            Image(systemName: "bubble.left.and.bubble.right.fill")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Theme.fg)
                .frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.track))
                .overlay(alignment: .topTrailing) {
                    if unread > 0 {
                        Text(unread > 9 ? "9+" : "\(unread)")
                            .font(.system(size: 11, weight: .heavy))
                            .foregroundStyle(Theme.onAccent)
                            .padding(.horizontal, 5)
                            .frame(minWidth: 18, minHeight: 18)
                            .background(Capsule().fill(Theme.ember))
                            .offset(x: 5, y: -5)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(unread > 0 ? L("Chat, \(unread) neu", "Chat, \(unread) new") : L("Chat", "Chat"))
    }
}

/// Chat während Train Together (Joshi, 03.11.2026). Nur für die laufende Sitzung, nichts wird gespeichert.
struct TogetherChatSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft = ""
    @State private var rejected = false
    @FocusState private var focused: Bool

    /// Kurze Antworten für zwischen zwei Sätzen, ohne tippen.
    private let quick = [
        L("Bin dran", "My turn"),
        L("Noch ein Satz", "One more set"),
        L("Gerät ist besetzt", "Machine is taken"),
        L("Stark! 💪", "Strong! 💪"),
        L("Fertig für heute", "Done for today"),
    ]

    var body: some View {
        let service = TogetherService.shared
        NavigationStack {
            VStack(spacing: 0) {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 8) {
                            Text(L("Nur für diese Sitzung. Nach dem Training ist der Chat weg.",
                                   "Only for this session. The chat is gone after the workout."))
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Theme.muted)
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                            ForEach(service.chat) { message in
                                TogetherChatBubble(message: message)
                                    .id(message.id)
                            }
                        }
                        .padding(16)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .onAppear {
                        proxy.scrollTo(service.chat.last?.id, anchor: .bottom)
                    }
                    .onChange(of: service.chat.count) {
                        service.markChatRead()
                        withAnimation(.snappy) {
                            proxy.scrollTo(service.chat.last?.id, anchor: .bottom)
                        }
                    }
                }

                if service.isInSession {
                    composer(service)
                } else {
                    Text(L("Die Sitzung ist beendet.", "The session has ended."))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, minHeight: 52)
                }
            }
            .background(Theme.bg)
            .navigationTitle(L("Chat", "Chat"))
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
            .onAppear {
                service.markChatRead()
            }
            .onDisappear {
                service.markChatRead()
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func composer(_ service: TogetherService) -> some View {
        VStack(spacing: 8) {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(quick, id: \.self) { text in
                        Button {
                            send(text, service)
                        } label: {
                            Text(text)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Theme.fg)
                                .padding(.horizontal, 12)
                                .frame(minHeight: 36)
                                .background(Capsule().fill(Theme.track))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
            .scrollIndicators(.hidden)

            if rejected {
                Text(L("Diese Nachricht geht so nicht raus.", "This message can't be sent like that."))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.ember)
                    .padding(.horizontal, 16)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack(spacing: 8) {
                TextField(L("Nachricht", "Message"), text: $draft, axis: .vertical)
                    .lineLimit(1...4)
                    .focused($focused)
                    .submitLabel(.send)
                    .onSubmit { send(draft, service) }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.track))
                    .onChange(of: draft) { _, new in
                        rejected = false
                        if new.count > CrewNameFilter.maxTextLength {
                            draft = String(new.prefix(CrewNameFilter.maxTextLength))
                        }
                    }
                Button {
                    send(draft, service)
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundStyle(Theme.onAccent)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(Theme.ember))
                }
                .buttonStyle(.plain)
                .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .opacity(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.4 : 1)
                .accessibilityLabel(L("Senden", "Send"))
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
        }
        .padding(.top, 8)
        .background(Theme.bg)
    }

    private func send(_ text: String, _ service: TogetherService) {
        if service.sendChat(text) {
            Haptics.tap()
            if text == draft { draft = "" }
        } else if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            rejected = true
        }
    }
}

private struct TogetherChatBubble: View {
    let message: TogetherChatMessage

    var body: some View {
        HStack {
            if message.mine { Spacer(minLength: 48) }
            VStack(alignment: message.mine ? .trailing : .leading, spacing: 2) {
                if !message.mine {
                    Text(message.name)
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundStyle(Theme.data)
                }
                Text(message.text)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(message.mine ? Theme.onAccent : Theme.fg)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(message.mine ? Theme.ember : Theme.track))
                Text(message.sentAt, format: .dateTime.hour().minute())
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            if !message.mine { Spacer(minLength: 48) }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: Im Trainingsstart

/// Wer aus deinen Crews gerade trainiert. Einladen geht über Nachrichten, auch wenn ihr nicht im selben Gym seid.
struct CrewLiveCard: View {
    var body: some View {
        let live = CrewService.shared.liveMembers
        if !live.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(L("AUS DEINER CREW GERADE IM TRAINING", "FROM YOUR CREW, TRAINING NOW"))
                    .font(.system(size: 11, weight: .heavy))
                    .tracking(0.8)
                    .foregroundStyle(Theme.data)
                ForEach(live) { member in
                    HStack(spacing: 10) {
                        CrewAvatar(name: member.name, isMe: false)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(member.name)
                                .font(.system(size: 15, weight: .heavy))
                                .foregroundStyle(Theme.fg)
                                .lineLimit(1)
                            if let since = member.liveSince {
                                Text(L("seit \(minutes(since)) Min.", "for \(minutes(since)) min"))
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(Theme.muted)
                            }
                        }
                        Spacer(minLength: 4)
                        ShareLink(item: TrainTogetherActivity(title: "Freies Training"),
                                  preview: SharePreview(L("Zusammen trainieren", "Train together"))) {
                            Text(L("Einladen", "Invite"))
                                .font(.system(size: 13, weight: .heavy))
                                .foregroundStyle(Theme.onAccent)
                                .padding(.horizontal, 14)
                                .frame(minHeight: 40)
                                .background(Capsule().fill(Theme.data))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L("\(member.name) zum gemeinsamen Training einladen", "Invite \(member.name) to train together"))
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(radius: 20, padding: 14)
        }
    }

    private func minutes(_ since: Date) -> Int {
        max(1, Int(Date.now.timeIntervalSince(since) / 60))
    }
}

/// „Zusammen“ oben rechts in „Training starten“ (Design E, 02.11.2026).
struct TogetherStartSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var showOptions = false

    var body: some View {
        let service = TogetherService.shared
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if service.connection != .off {
                        TogetherPartnerBar()
                    }
                    CrewLiveCard()

                    VStack(alignment: .leading, spacing: 10) {
                        Text(L("Ein Plan für euch alle, und jeder trackt seine eigenen Sätze. Du siehst, wo die anderen gerade sind, spürst, wenn du dran bist, und könnt euch schreiben.",
                               "One plan for all of you, everyone tracks their own sets. See where the others are, feel when it's your turn and message each other."))
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                        Label {
                            Text(L("Geht auch, wenn ihr in verschiedenen Gyms seid: Lad über Nachrichten oder FaceTime ein. Im selben Raum reicht es, die iPhones aneinanderzuhalten. Alle brauchen Rerack und Internet.",
                                   "Works even if you're in different gyms: invite via Messages or FaceTime. In the same room, just hold your iPhones together. Everyone needs Rerack and internet."))
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Theme.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        } icon: {
                            Image(systemName: "location.slash")
                                .foregroundStyle(Theme.data)
                        }
                    }
                    .glassCard(padding: 16)

                    ShareLink(item: TrainTogetherActivity(title: "Freies Training"),
                              preview: SharePreview(L("Zusammen trainieren", "Train together"))) {
                        Label(service.isInSession ? L("Weitere einladen", "Invite more") : L("Einladen und starten", "Invite and start"),
                              systemImage: "shareplay")
                    }
                    .buttonStyle(ChunkyButtonStyle())

                    Button {
                        showOptions = true
                    } label: {
                        Text(L("Name und Gewichte einstellen", "Set name and weights"))
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(Theme.fg)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.plain)
                }
                .padding(16)
            }
            .background(Theme.bg)
            .navigationTitle(L("Zusammen trainieren", "Train together"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Schließen", "Close")) { dismiss() }
                }
            }
            .sheet(isPresented: $showOptions) {
                TogetherOptionsSheet()
            }
        }
        .presentationDetents([.large])
    }
}
