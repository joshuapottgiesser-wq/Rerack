//
//  CrewDetailView.swift
//
//  Eine Crew als Feed (Design A, Joshi, 03.11.2026): oben die Mitglieder mit Wochen-Ring, darunter die
//  angeheftete Challenge, dann der Feed aus automatischen Einträgen und eigenen Beiträgen mit Anfeuern und
//  Kommentaren. Verwaltung (einladen, melden, ausblenden, entfernen, verlassen) im Menü oben und an den Ringen.
//  Bausteine des Feeds in `CrewFeedViews.swift`.
//

import CloudKit
import SwiftUI

struct CrewDetailView: View {
    /// Nur die ID, damit die Ansicht jeden neuen Stand aus `CrewService` zeigt.
    let crewID: String

    @Environment(\.dismiss) private var dismiss
    @State private var showInvite = false
    @State private var showComposer = false
    @State private var confirmLeave = false
    @State private var memberAction: CrewMember?
    @State private var commentsFor: CrewFeedTarget?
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
        let blocked = service.blocked
        let members = crew.members.filter { !blocked.contains($0.id) }
        let weekKey = CrewProgress.weekKey()
        let feed = crew.feed(hiding: blocked)

        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                memberRings(crew, members: members, weekKey: weekKey, myID: service.myID)
                if members.count <= 1 {
                    Button {
                        showInvite = true
                    } label: {
                        Label(L("Freunde einladen", "Invite friends"), systemImage: "person.badge.plus")
                    }
                    .buttonStyle(ChunkyButtonStyle())
                }
                challengeCard(crew, service: service)

                if feed.isEmpty {
                    Text(L("Noch nichts los. Nach dem nächsten Training steht es hier, oder schreib über + etwas an deine Crew.",
                           "Nothing here yet. Your next workout shows up here, or write something to your crew with +."))
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 8)
                } else {
                    ForEach(feed.prefix(60)) { item in
                        CrewPostCard(item: item, crew: crew, service: service) {
                            commentsFor = CrewFeedTarget(id: item.id)
                        }
                    }
                }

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
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    Haptics.tap()
                    showComposer = true
                } label: {
                    Image(systemName: "plus")
                        .fontWeight(.bold)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(L("Beitrag schreiben", "Write a post"))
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
        .sheet(isPresented: $showComposer) {
            CrewComposerSheet(crewID: crew.id)
        }
        .sheet(item: $commentsFor) { target in
            CrewCommentsSheet(crewID: crew.id, itemID: target.id)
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
            Text(L("Ausblenden gilt nur auf deinem iPhone und blendet auch Beiträge und Kommentare aus.",
                   "Hiding only applies on your iPhone and also hides posts and comments."))
        }
        .alert(L("Danke, wir schauen uns das an.", "Thanks, we'll take a look."), isPresented: $reportDone) {
            Button(L("OK", "OK"), role: .cancel) {}
        }
    }

    // MARK: Mitglieder

    /// Ringe wie im Entwurf A: eigener zuerst, dann nach Namen. Keine Rangliste.
    private func memberRings(_ crew: Crew, members: [CrewMember], weekKey: String, myID: String?) -> some View {
        let sorted = members.sorted { lhs, rhs in
            if lhs.id == myID { return true }
            if rhs.id == myID { return false }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
        let visible = Crew(zoneID: crew.zoneID, isOwner: crew.isOwner, share: crew.share, name: crew.name,
                           members: members, events: [], challenges: [])
        let fire = visible.campfire(weekKey: weekKey)
        return VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(sorted) { member in
                        let isMe = member.id == myID
                        Button {
                            if !isMe { memberAction = member }
                        } label: {
                            CrewMemberRing(member: member, crew: crew, weekKey: weekKey, isMe: isMe)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint(isMe ? "" : L("Optionen für \(member.name)", "Options for \(member.name)"))
                    }
                }
                .padding(.horizontal, 2)
            }
            .scrollIndicators(.hidden)
            if fire.target > 0 {
                Text(L("Diese Woche \(fire.done) von \(fire.target) Trainings eurer Wochenziele",
                       "This week \(fire.done) of \(fire.target) workouts of your weekly goals"))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
        }
    }

    // MARK: Challenge

    @ViewBuilder
    private func challengeCard(_ crew: Crew, service: CrewService) -> some View {
        let current = crew.currentChallenge()
        VStack(alignment: .leading, spacing: 10) {
            if let current {
                let progress = crew.progress(of: current)
                let reached = progress.done >= progress.target
                let running = current.end > .now
                HStack {
                    Text(running ? L("CHALLENGE · BIS \(Fmt.weekday(current.end).uppercased())", "CHALLENGE · UNTIL \(Fmt.weekday(current.end).uppercased())")
                                 : L("CHALLENGE · VORBEI", "CHALLENGE · OVER"))
                        .font(.system(size: 11, weight: .heavy))
                        .tracking(0.8)
                        .foregroundStyle(Theme.ember)
                    Spacer()
                    Text(L("von \(current.startedBy)", "by \(current.startedBy)"))
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }
                Text(current.template.title)
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundStyle(Theme.fg)
                    .fixedSize(horizontal: false, vertical: true)
                ProgressBar(value: Double(progress.done) / Double(max(progress.target, 1)), color: Theme.ember, height: 8)
                Text(challengeText(progress: progress, reached: reached, running: running))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(reached ? Theme.data : Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                if !running {
                    templateMenu(crew, service: service)
                }
            } else {
                Text("Challenge")
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(Theme.fg)
                Text(L("Eine Vorlage wählen, und alle ziehen mit.", "Pick a template and everyone joins in."))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                templateMenu(crew, service: service)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: 14)
    }

    private func challengeText(progress: (done: Int, target: Int), reached: Bool, running: Bool) -> String {
        let count = "\(min(progress.done, progress.target)) / \(progress.target)"
        if reached { return L("Geschafft · \(count)", "Done · \(count)") }
        if running { return count }
        return count + " · " + L("Nächstes Mal wieder.", "Next time.")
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
}

/// Für `.sheet(item:)`: welcher Eintrag seine Kommentare zeigt.
struct CrewFeedTarget: Identifiable {
    let id: String
}

/// Runder Anfangsbuchstabe statt Profilbild.
struct CrewAvatar: View {
    let name: String
    let isMe: Bool
    var size: CGFloat = 32

    var body: some View {
        Text(String(name.prefix(1)).uppercased())
            .font(.system(size: size * 0.42, weight: .heavy))
            .foregroundStyle(isMe ? Theme.onAccent : Theme.fg)
            .frame(width: size, height: size)
            .background(Circle().fill(isMe ? Theme.ember : Theme.track))
            .accessibilityHidden(true)
    }
}
