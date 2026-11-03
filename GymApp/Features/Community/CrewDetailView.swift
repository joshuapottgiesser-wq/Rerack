//
//  CrewDetailView.swift
//
//  Eine Crew: Lagerfeuer (Trainings der Woche gegen alle Wochenziele), Mitglieder, Challenge aus festen Vorlagen,
//  leiser Feed und die Verwaltung (einladen, melden, ausblenden, entfernen, verlassen).
//  Bewusst nicht: Chat, Fotos, Gewichte, Ranglisten. Entwürfe: Design-Canvas `CrewFeuer` und `CrewFeed`.
//

import CloudKit
import SwiftUI

struct CrewDetailView: View {
    /// Nur die ID, damit die Ansicht jeden neuen Stand aus `CrewService` zeigt.
    let crewID: String

    @Environment(\.dismiss) private var dismiss
    @State private var showInvite = false
    @State private var confirmLeave = false
    @State private var memberAction: CrewMember?
    @State private var reportDone = false

    var body: some View {
        let service = CrewService.shared
        ZStack {
            GlowBackground()
            if let crew = service.crews.first(where: { $0.id == crewID }) {
                content(crew, service: service)
            } else {
                Text(L("Diese Crew gibt es nicht mehr.", "This crew no longer exists."))
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .padding(24)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await service.refreshIfHasCrews(minimumAge: 30)
        }
    }

    @ViewBuilder
    private func content(_ crew: Crew, service: CrewService) -> some View {
        let members = crew.members.filter { !service.blocked.contains($0.id) }
        let visible = Crew(zoneID: crew.zoneID, isOwner: crew.isOwner, share: crew.share, name: crew.name, members: members,
                           events: crew.events.filter { !service.blocked.contains($0.memberID) }, challenges: crew.challenges)
        let weekKey = CrewProgress.weekKey()

        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                campfire(visible, weekKey: weekKey)
                memberCard(visible, weekKey: weekKey, myID: service.myID)
                if members.count <= 1 {
                    Button {
                        showInvite = true
                    } label: {
                        Label(L("Freunde einladen", "Invite friends"), systemImage: "person.badge.plus")
                    }
                    .buttonStyle(ChunkyButtonStyle())
                }
                challengeCard(visible, service: service)
                if !TogetherService.shared.isInSession {
                    TogetherInviteRow(title: "Freies Training")
                }
                feed(visible, myID: service.myID)
                if let error = service.lastError {
                    Text(error)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.ember)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .refreshable {
            await service.refresh()
        }
        .navigationTitle(crew.name)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    if members.count < CrewService.maxMembers {
                        Button {
                            showInvite = true
                        } label: {
                            Label(L("Freunde einladen", "Invite friends"), systemImage: "person.badge.plus")
                        }
                    }
                    Button(role: .destructive) {
                        confirmLeave = true
                    } label: {
                        Label(crew.isOwner ? L("Crew auflösen", "Dissolve crew") : L("Crew verlassen", "Leave crew"),
                              systemImage: "rectangle.portrait.and.arrow.right")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .fontWeight(.bold)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(L("Mehr", "More"))
            }
        }
        .sheet(isPresented: $showInvite) {
            CrewInviteSheet(crew: crew)
        }
        .confirmationDialog(crew.isOwner ? L("Crew für alle auflösen?", "Dissolve crew for everyone?") : L("Crew verlassen?", "Leave crew?"),
                            isPresented: $confirmLeave, titleVisibility: .visible) {
            Button(crew.isOwner ? L("Auflösen", "Dissolve") : L("Verlassen", "Leave"), role: .destructive) {
                Task {
                    if crew.isOwner {
                        await service.dissolve(crew)
                    } else {
                        await service.leave(crew)
                    }
                    dismiss()
                }
            }
            Button(L("Abbrechen", "Cancel"), role: .cancel) {}
        } message: {
            Text(crew.isOwner
                 ? L("Alle Einträge sind danach für alle weg. Deine Trainings bleiben auf deinem iPhone.", "All entries are gone for everyone. Your workouts stay on your iPhone.")
                 : L("Deine Einträge in der Crew werden gelöscht. Deine Trainings bleiben auf deinem iPhone.", "Your crew entries are deleted. Your workouts stay on your iPhone."))
        }
        .confirmationDialog(memberAction?.name ?? "", isPresented: Binding(get: { memberAction != nil }, set: { if !$0 { memberAction = nil } }),
                            titleVisibility: .visible, presenting: memberAction) { member in
            Button(L("Melden", "Report"), role: .destructive) {
                Task { reportDone = await service.report(member, in: crew) }
            }
            Button(L("Ausblenden", "Hide")) {
                service.block(member)
            }
            if crew.isOwner {
                Button(L("Aus der Crew entfernen", "Remove from crew"), role: .destructive) {
                    Task { await service.remove(member, from: crew) }
                }
            }
            Button(L("Abbrechen", "Cancel"), role: .cancel) {}
        } message: { _ in
            Text(L("Ausblenden gilt nur auf deinem iPhone.", "Hiding only applies on your iPhone."))
        }
        .alert(L("Danke, wir schauen uns das an.", "Thanks, we'll take a look."), isPresented: $reportDone) {
            Button(L("OK", "OK"), role: .cancel) {}
        }
    }

    // MARK: Lagerfeuer

    private func campfire(_ crew: Crew, weekKey: String) -> some View {
        let fire = crew.campfire(weekKey: weekKey)
        let left = max(fire.target - fire.done, 0)
        return VStack(spacing: 10) {
            Text(headline(left: left, target: fire.target))
                .font(AppFont.title(24))
                .foregroundStyle(Theme.fg)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            CampfireIcon(progress: fire.target > 0 ? Double(fire.done) / Double(fire.target) : 0)
                .accessibilityHidden(true)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(fire.done)")
                    .font(AppFont.number(52))
                    .foregroundStyle(Theme.fg)
                    .monospacedDigit()
                Text("/ \(fire.target)")
                    .font(AppFont.number(26))
                    .foregroundStyle(Theme.muted)
                    .monospacedDigit()
            }
            Text(L("Trainings diese Woche. Ziel sind alle Wochenziele zusammen.", "Workouts this week. The goal is all weekly goals together."))
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .glassCard(padding: 16)
        .accessibilityElement(children: .combine)
    }

    private func headline(left: Int, target: Int) -> String {
        if target == 0 { return L("Euer Feuer wartet auf das erste Holz", "Your fire is waiting for its first log") }
        if left == 0 { return L("Euer Feuer brennt ganz", "Your fire is burning bright") }
        return left == 1
            ? L("Noch 1 Training, dann brennt euer Feuer ganz", "1 more workout and your fire burns bright")
            : L("Noch \(left) Trainings, dann brennt euer Feuer ganz", "\(left) more workouts and your fire burns bright")
    }

    // MARK: Mitglieder

    private func memberCard(_ crew: Crew, weekKey: String, myID: String?) -> some View {
        // Eigene Zeile zuerst, dann nach Namen. Keine Rangliste.
        let sorted = crew.members.sorted { lhs, rhs in
            if lhs.id == myID { return true }
            if rhs.id == myID { return false }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
        return VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: L("Wer hat Holz nachgelegt", "Who added wood"),
                         detail: crew.members.count == 1 ? L("1 in der Crew", "1 in the crew") : L("\(crew.members.count) in der Crew", "\(crew.members.count) in the crew"))
            ForEach(sorted) { member in
                memberRow(member, crew: crew, weekKey: weekKey, isMe: member.id == myID)
            }
        }
        .glassCard(padding: 14)
    }

    private func memberRow(_ member: CrewMember, crew: Crew, weekKey: String, isMe: Bool) -> some View {
        let done = crew.doneThisWeek(member, weekKey: weekKey)
        let pausing = crew.isPausing(member) && done == 0
        return HStack(spacing: 10) {
            CrewAvatar(name: member.name, isMe: isMe)
            VStack(alignment: .leading, spacing: 1) {
                Text(isMe ? L("Du", "You") : member.name)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Theme.fg)
                    .lineLimit(1)
                if member.streak > 1 {
                    Text(L("\(member.streak) Wochen in Folge", "\(member.streak) weeks in a row"))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                }
            }
            Spacer(minLength: 4)
            HStack(spacing: 4) {
                ForEach(0..<member.goal, id: \.self) { index in
                    Circle()
                        .fill(index < done ? Theme.ember : Color.clear)
                        .overlay(Circle().strokeBorder(index < done ? Color.clear : Theme.trackStrong, lineWidth: 2))
                        .frame(width: 10, height: 10)
                }
            }
            .accessibilityHidden(true)
            Text(statusText(member, done: done, pausing: pausing))
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(done >= member.goal ? Theme.data : Theme.muted)
                .frame(width: 78, alignment: .trailing)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            if !isMe {
                Button {
                    memberAction = member
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Theme.muted)
                        .frame(width: 30, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("Optionen für \(member.name)", "Options for \(member.name)"))
            }
        }
        .frame(minHeight: 44)
    }

    private func statusText(_ member: CrewMember, done: Int, pausing: Bool) -> String {
        if done >= member.goal { return L("Geschafft", "Done") }
        if member.inComeback { return L("Im Comeback", "Comeback") }
        if pausing { return L("Macht Pause", "On a break") }
        return L("Noch \(member.goal - done)", "\(member.goal - done) to go")
    }

    // MARK: Challenge

    @ViewBuilder
    private func challengeCard(_ crew: Crew, service: CrewService) -> some View {
        let current = crew.currentChallenge()
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "Challenge")
            if let current {
                let progress = crew.progress(of: current)
                let reached = progress.done >= progress.target
                let running = current.end > .now
                Text(current.template.title)
                    .font(.system(size: 16, weight: .heavy))
                    .foregroundStyle(Theme.fg)
                    .fixedSize(horizontal: false, vertical: true)
                ProgressBar(value: Double(progress.done) / Double(max(progress.target, 1)), color: Theme.data, height: 10)
                Text(challengeText(current, progress: progress, reached: reached, running: running))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(reached ? Theme.data : Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                if !running {
                    templateMenu(crew, service: service)
                }
            } else {
                Text(L("Eine Vorlage wählen, und alle ziehen mit. Eine Belohnung gibt es nur fürs Dranbleiben.", "Pick a template and everyone joins in. The only reward is showing up."))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                templateMenu(crew, service: service)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: 14)
    }

    private func challengeText(_ challenge: CrewChallenge, progress: (done: Int, target: Int), reached: Bool, running: Bool) -> String {
        let count = "\(min(progress.done, progress.target)) / \(progress.target)"
        if reached { return L("Geschafft, stark! \(count)", "You did it! \(count)") }
        if running { return count + " · " + L("bis \(Fmt.weekday(challenge.end))", "until \(Fmt.weekday(challenge.end))") }
        return count + " · " + L("Vorbei. Nächstes Mal wieder, kein Drama.", "It's over. Next time, no drama.")
    }

    private func templateMenu(_ crew: Crew, service: CrewService) -> some View {
        Menu {
            ForEach(CrewChallengeTemplate.allCases) { template in
                Button(template.title) {
                    Task { await service.start(template, in: crew) }
                }
            }
        } label: {
            Label(L("Challenge starten", "Start challenge"), systemImage: "flag.checkered")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Theme.fg)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.track))
        }
    }

    // MARK: Leiser Feed

    @ViewBuilder
    private func feed(_ crew: Crew, myID: String?) -> some View {
        let calendar = Calendar.current
        let names = Dictionary(crew.members.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        let days = Dictionary(grouping: crew.events.filter { names[$0.memberID] != nil }) { calendar.startOfDay(for: $0.day) }
        let sortedDays = days.keys.sorted(by: >).prefix(7)

        if !sortedDays.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: L("Was los ist", "What's going on"))
                    .padding(.top, 4)
                ForEach(Array(sortedDays), id: \.self) { day in
                    Text(dayTitle(day, calendar: calendar))
                        .font(AppFont.label)
                        .foregroundStyle(Theme.muted)
                        .padding(.top, 4)
                    ForEach(days[day, default: []].sorted { $0.id < $1.id }) { event in
                        feedRow(event, name: names[event.memberID] ?? "", isMe: event.memberID == myID)
                    }
                }
            }
        }
    }

    private func dayTitle(_ day: Date, calendar: Calendar) -> String {
        if calendar.isDateInToday(day) { return L("Heute", "Today") }
        if calendar.isDateInYesterday(day) { return L("Gestern", "Yesterday") }
        return Fmt.longDay(day)
    }

    private func feedRow(_ event: CrewEvent, name: String, isMe: Bool) -> some View {
        HStack(spacing: 12) {
            CrewAvatar(name: name, isMe: isMe)
            Text(feedText(event, name: name, isMe: isMe))
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Theme.fg)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Image(systemName: symbol(event.kind))
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(event.kind == .record ? Theme.goldInk : Theme.muted)
                .accessibilityHidden(true)
        }
        .glassCard(radius: 18, padding: 12)
        .accessibilityElement(children: .combine)
    }

    private func feedText(_ event: CrewEvent, name: String, isMe: Bool) -> String {
        switch (event.kind, isMe) {
        case (.trained, true): return L("Du hast trainiert", "You trained")
        case (.trained, false): return L("\(name) hat trainiert", "\(name) trained")
        case (.goal, true): return L("Du hast das Wochenziel geschafft", "You hit the weekly goal")
        case (.goal, false): return L("\(name) hat das Wochenziel geschafft", "\(name) hit the weekly goal")
        case (.comeback, true): return L("Du bist zurück", "You're back")
        case (.comeback, false): return L("\(name) ist zurück", "\(name) is back")
        case (.record, true):
            return event.count == 1 ? L("Du hattest einen neuen Rekord", "You set a new record") : L("Du hattest \(event.count) neue Rekorde", "You set \(event.count) new records")
        case (.record, false):
            return event.count == 1 ? L("\(name) hatte einen neuen Rekord", "\(name) set a new record") : L("\(name) hatte \(event.count) neue Rekorde", "\(name) set \(event.count) new records")
        }
    }

    private func symbol(_ kind: CrewEventKind) -> String {
        switch kind {
        case .trained: return "checkmark"
        case .goal: return "flame.fill"
        case .record: return "trophy.fill"
        case .comeback: return "arrow.uturn.up"
        }
    }
}

/// Runder Anfangsbuchstabe statt Profilbild.
private struct CrewAvatar: View {
    let name: String
    let isMe: Bool

    var body: some View {
        Text(String(name.prefix(1)).uppercased())
            .font(.system(size: 13, weight: .heavy))
            .foregroundStyle(isMe ? Theme.onAccent : Theme.fg)
            .frame(width: 32, height: 32)
            .background(Circle().fill(isMe ? Theme.ember : Theme.track))
            .accessibilityHidden(true)
    }
}
