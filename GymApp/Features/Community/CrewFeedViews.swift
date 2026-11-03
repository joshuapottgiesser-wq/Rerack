//
//  CrewFeedViews.swift
//
//  Bausteine des Crew-Feeds (Design A, Joshi, 03.11.2026): Mitglieder-Ring, Beitragskarte mit Anfeuern und
//  Kommentaren, Fenster zum Schreiben und die Kommentare. Freitext höchstens 200 Zeichen, gefiltert, meldbar.
//

import SwiftUI

// MARK: Mitglieder-Ring

/// Ring um den Anfangsbuchstaben: Fortschritt zum eigenen Wochenziel, darunter ein kurzer Stand.
struct CrewMemberRing: View {
    let member: CrewMember
    let crew: Crew
    let weekKey: String
    let isMe: Bool

    var body: some View {
        let done = crew.doneThisWeek(member, weekKey: weekKey)
        let reached = done >= member.goal
        let live = member.isLive()
        let pausing = crew.isPausing(member) && done == 0
        let fraction = live || reached ? 1 : Double(done) / Double(max(member.goal, 1))
        let color: Color = live ? Theme.ember : reached ? Theme.data : Theme.ember

        VStack(spacing: 5) {
            ZStack {
                Circle()
                    .stroke(Theme.track, lineWidth: 3)
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(color, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                CrewAvatar(name: member.name, isMe: isMe, size: 46)
            }
            .frame(width: 56, height: 56)
            Text(isMe ? L("Du", "You") : member.name)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.fg)
                .lineLimit(1)
            Text(status(done: done, reached: reached, live: live, pausing: pausing))
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(live ? Theme.ember : reached ? Theme.data : Theme.muted)
                .lineLimit(1)
        }
        .frame(width: 60)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel((isMe ? L("Du", "You") : member.name) + ", "
                            + status(done: done, reached: reached, live: live, pausing: pausing))
    }

    private func status(done: Int, reached: Bool, live: Bool, pausing: Bool) -> String {
        if live { return L("im Gym", "training") }
        if reached { return L("Ziel", "Goal") }
        if member.inComeback { return L("Comeback", "Comeback") }
        if pausing { return L("Pause", "Break") }
        return "\(done)/\(member.goal)"
    }
}

// MARK: Beitragskarte

struct CrewPostCard: View {
    let item: CrewFeedItem
    let crew: Crew
    let service: CrewService
    let onComments: () -> Void

    @State private var confirmDelete = false
    @State private var reportDone = false

    private var author: CrewMember? { crew.members.first { $0.id == item.memberID } }
    private var name: String { author?.name ?? L("Mitglied", "Member") }
    private var isMe: Bool { item.memberID == service.myID }

    var body: some View {
        let cheers = crew.cheers(for: item.id, hiding: service.blocked)
        let comments = crew.comments(for: item.id, hiding: service.blocked)
        let cheered = cheers.contains { $0.memberID == service.myID }

        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                CrewAvatar(name: name, isMe: isMe, size: 36)
                VStack(alignment: .leading, spacing: 1) {
                    Text(isMe ? L("Du", "You") : name)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Theme.fg)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                tag
                menu
            }

            Text(text)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.fg)
                .fixedSize(horizontal: false, vertical: true)

            let tiles = stats
            if !tiles.isEmpty {
                HStack(spacing: 8) {
                    ForEach(tiles, id: \.label) { tile in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(tile.value)
                                .font(.system(size: 17, weight: .heavy))
                                .foregroundStyle(Theme.fg)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Text(tile.label)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Theme.muted)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.track))
                    }
                }
                .accessibilityElement(children: .combine)
            }

            HStack(spacing: 8) {
                Button {
                    Haptics.tap()
                    Task { await service.toggleCheer(item.id, in: crew) }
                } label: {
                    Label(cheers.isEmpty ? L("Anfeuern", "Cheer") : "\(cheers.count)",
                          systemImage: cheered ? "flame.fill" : "flame")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundStyle(cheered ? Theme.ember : Theme.fg)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 36)
                        .background(Capsule().fill(cheered ? Theme.emberSoft : Theme.track))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(cheered ? L("Anfeuern zurücknehmen", "Undo cheer") : L("Anfeuern", "Cheer"))
                .accessibilityValue(L("\(cheers.count) angefeuert", "\(cheers.count) cheers"))

                Button(action: onComments) {
                    Label(comments.isEmpty ? L("Kommentieren", "Comment") : "\(comments.count)",
                          systemImage: "bubble.left")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundStyle(Theme.fg)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 36)
                        .background(Capsule().fill(Theme.track))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("Kommentare", "Comments"))
                .accessibilityValue("\(comments.count)")

                Spacer(minLength: 0)
            }
            if let last = comments.last {
                // Letzter Kommentar als Vorschau, Antippen öffnet alle.
                Button(action: onComments) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(memberName(last.memberID))
                            .font(.system(size: 13, weight: .heavy))
                            .foregroundStyle(Theme.fg)
                        Text(last.text)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Theme.muted)
                            .lineLimit(2)
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .glassCard(radius: 20, padding: 14)
        .confirmationDialog(L("Beitrag löschen?", "Delete post?"), isPresented: $confirmDelete, titleVisibility: .visible) {
            Button(L("Löschen", "Delete"), role: .destructive) {
                if case .post(let post) = item.content {
                    Task { await service.deletePost(post, in: crew) }
                }
            }
            Button(L("Abbrechen", "Cancel"), role: .cancel) {}
        }
        .alert(L("Danke, wir schauen uns das an.", "Thanks, we'll take a look."), isPresented: $reportDone) {
            Button(L("OK", "OK"), role: .cancel) {}
        }
    }

    private func memberName(_ id: String) -> String {
        if id == service.myID { return L("Du", "You") }
        return crew.members.first { $0.id == id }?.name ?? L("Mitglied", "Member")
    }

    // MARK: Inhalt

    private var subtitle: String {
        let day = CrewFeedText.dayTitle(item.date)
        if case .event(let event) = item.content, event.kind == .trained, let title = event.title {
            return day + " · " + Names.show(title)
        }
        return day
    }

    private var text: String {
        switch item.content {
        case .post(let post): return post.text
        case .event(let event): return CrewFeedText.text(event, isMe: isMe)
        }
    }

    private var stats: [CrewStatTile] {
        guard case .event(let event) = item.content else { return [] }
        switch event.kind {
        case .trained:
            var result: [CrewStatTile] = []
            if let minutes = event.minutes { result.append(CrewStatTile(value: "\(minutes) min", label: L("Dauer", "Duration"))) }
            if let sets = event.sets { result.append(CrewStatTile(value: "\(sets)", label: L("Sätze", "Sets"))) }
            return result
        case .goal:
            guard let streak = author?.streak, streak > 1 else { return [] }
            return [CrewStatTile(value: "\(streak)", label: L("Wochen in Folge", "Weeks in a row"))]
        case .record:
            guard let exercise = event.exercise, let weight = event.weight, let reps = event.reps else { return [] }
            let value = weight > 0 ? "\(Fmt.kg(weight)) kg × \(reps)" : L("\(reps) Wdh.", "\(reps) reps")
            return [CrewStatTile(value: value, label: Names.show(exercise))]
        case .comeback:
            return []
        }
    }

    @ViewBuilder
    private var tag: some View {
        let (label, color, background): (String, Color, Color) = {
            switch item.content {
            case .post: return (L("Beitrag", "Post"), Theme.ember, Theme.emberSoft)
            case .event(let event):
                switch event.kind {
                case .trained: return (L("Training", "Workout"), Theme.muted, Theme.track)
                case .goal: return (L("Wochenziel", "Weekly goal"), Theme.data, Theme.dataSoft)
                case .record: return (L("Rekord", "Record"), Theme.goldInk, Theme.track)
                case .comeback: return (L("Comeback", "Comeback"), Theme.xp, Theme.xpSoft)
                }
            }
        }()
        Text(label)
            .font(.system(size: 11, weight: .heavy))
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(background))
    }

    @ViewBuilder
    private var menu: some View {
        let isPost: Bool = { if case .post = item.content { return true } else { return false } }()
        let canDelete = isPost && service.canDelete(authorID: item.memberID, in: crew)
        if canDelete || !isMe {
            Menu {
                if canDelete {
                    Button(role: .destructive) {
                        confirmDelete = true
                    } label: {
                        Label(L("Löschen", "Delete"), systemImage: "trash")
                    }
                }
                if !isMe {
                    if case .post(let post) = item.content {
                        Button(role: .destructive) {
                            Task { reportDone = await service.report(text: post.text, by: name, in: crew) }
                        } label: {
                            Label(L("Beitrag melden", "Report post"), systemImage: "exclamationmark.bubble")
                        }
                    }
                    if let author {
                        Button {
                            service.block(author)
                        } label: {
                            Label(L("\(name) ausblenden", "Hide \(name)"), systemImage: "eye.slash")
                        }
                    }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Theme.muted)
                    .frame(width: 32, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(L("Optionen", "Options"))
        }
    }
}

struct CrewStatTile: Hashable {
    let value: String
    let label: String
}

/// Texte für automatische Einträge, nüchtern wie der Rest der App.
enum CrewFeedText {
    static func dayTitle(_ date: Date, calendar: Calendar = .current) -> String {
        if calendar.isDateInToday(date) { return L("Heute", "Today") }
        if calendar.isDateInYesterday(date) { return L("Gestern", "Yesterday") }
        return Fmt.shortDay(date)
    }

    static func text(_ event: CrewEvent, isMe: Bool) -> String {
        switch (event.kind, isMe) {
        case (.trained, true): return L("Du hast trainiert.", "You trained.")
        case (.trained, false): return L("Hat trainiert.", "Trained.")
        case (.goal, true): return L("Du hast dein Wochenziel geschafft.", "You hit your weekly goal.")
        case (.goal, false): return L("Hat das Wochenziel geschafft.", "Hit the weekly goal.")
        case (.comeback, true): return L("Du bist nach einer Pause zurück.", "You're back after a break.")
        case (.comeback, false): return L("Ist nach einer Pause zurück.", "Is back after a break.")
        case (.record, _):
            if let exercise = event.exercise {
                let more = event.count > 1 ? L(" (\(event.count) Rekorde)", " (\(event.count) records)") : ""
                return L("Neuer Rekord: \(Names.show(exercise))", "New record: \(Names.show(exercise))") + more
            }
            return event.count == 1 ? L("Neuer Rekord.", "New record.") : L("\(event.count) neue Rekorde.", "\(event.count) new records.")
        }
    }
}

// MARK: Schreiben

/// Eigener Beitrag über „+“.
struct CrewComposerSheet: View {
    let crewID: String

    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var sending = false
    @State private var problem: String?
    @FocusState private var focused: Bool

    var body: some View {
        let service = CrewService.shared
        let crew = service.crews.first { $0.id == crewID }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                TextField(L("Was willst du deiner Crew sagen?", "What do you want to tell your crew?"), text: $text, axis: .vertical)
                    .lineLimit(4...10)
                    .focused($focused)
                    .font(.system(size: 16, weight: .medium))
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.track))
                    .onChange(of: text) { _, new in
                        problem = nil
                        if new.count > CrewNameFilter.maxTextLength {
                            text = String(new.prefix(CrewNameFilter.maxTextLength))
                        }
                    }
                HStack {
                    Text(problem ?? L("Sieht nur deine Crew.", "Only your crew sees this."))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(problem == nil ? Theme.muted : Theme.ember)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Text("\(text.count)/\(CrewNameFilter.maxTextLength)")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .monospacedDigit()
                }
                Spacer()
            }
            .padding(16)
            .background(Theme.bg)
            .navigationTitle(L("Beitrag", "Post"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Abbrechen", "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Teilen", "Share")) {
                        guard let crew else { return }
                        guard CrewNameFilter.isTextAllowed(text) else {
                            problem = L("Dieser Text geht so nicht raus.", "This text can't be posted like that.")
                            return
                        }
                        sending = true
                        Task {
                            if await service.post(text, in: crew) {
                                Haptics.success()
                                dismiss()
                            } else {
                                problem = L("Teilen hat nicht geklappt. Prüfe deine Verbindung.", "Posting didn't work. Check your connection.")
                            }
                            sending = false
                        }
                    }
                    .fontWeight(.heavy)
                    .tint(Theme.ember)
                    .disabled(trimmed.isEmpty || sending || crew == nil)
                }
            }
            .onAppear { focused = true }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: Kommentare

struct CrewCommentsSheet: View {
    let crewID: String
    let itemID: String

    @Environment(\.dismiss) private var dismiss
    @State private var draft = ""
    @State private var sending = false
    @State private var problem: String?
    @State private var reportDone = false

    var body: some View {
        let service = CrewService.shared
        NavigationStack {
            Group {
                if let crew = service.crews.first(where: { $0.id == crewID }) {
                    let comments = crew.comments(for: itemID, hiding: service.blocked)
                    VStack(spacing: 0) {
                        ScrollViewReader { proxy in
                            ScrollView {
                                LazyVStack(alignment: .leading, spacing: 12) {
                                    if comments.isEmpty {
                                        Text(L("Noch keine Kommentare.", "No comments yet."))
                                            .font(.system(size: 14, weight: .medium))
                                            .foregroundStyle(Theme.muted)
                                            .frame(maxWidth: .infinity)
                                            .padding(.top, 24)
                                    }
                                    ForEach(comments) { comment in
                                        row(comment, crew: crew, service: service)
                                            .id(comment.id)
                                    }
                                }
                                .padding(16)
                            }
                            .scrollDismissesKeyboard(.interactively)
                            .onChange(of: comments.count) {
                                withAnimation(.snappy) { proxy.scrollTo(comments.last?.id, anchor: .bottom) }
                            }
                        }
                        composer(crew, service: service)
                    }
                } else {
                    Text(L("Diese Crew gibt es nicht mehr.", "This crew no longer exists."))
                        .foregroundStyle(Theme.muted)
                }
            }
            .background(Theme.bg)
            .navigationTitle(L("Kommentare", "Comments"))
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
            .alert(L("Danke, wir schauen uns das an.", "Thanks, we'll take a look."), isPresented: $reportDone) {
                Button(L("OK", "OK"), role: .cancel) {}
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func row(_ comment: CrewComment, crew: Crew, service: CrewService) -> some View {
        let isMe = comment.memberID == service.myID
        let author = crew.members.first { $0.id == comment.memberID }
        let name = isMe ? L("Du", "You") : (author?.name ?? L("Mitglied", "Member"))
        let canDelete = service.canDelete(authorID: comment.memberID, in: crew)
        return HStack(alignment: .top, spacing: 10) {
            CrewAvatar(name: author?.name ?? name, isMe: isMe)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(name)
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundStyle(Theme.fg)
                    Text(CrewFeedText.dayTitle(comment.createdAt))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                }
                Text(comment.text)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.fg)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            if canDelete || !isMe {
                Menu {
                    if canDelete {
                        Button(role: .destructive) {
                            Task { await service.deleteComment(comment, in: crew) }
                        } label: {
                            Label(L("Löschen", "Delete"), systemImage: "trash")
                        }
                    }
                    if !isMe {
                        Button(role: .destructive) {
                            Task { reportDone = await service.report(text: comment.text, by: name, in: crew) }
                        } label: {
                            Label(L("Kommentar melden", "Report comment"), systemImage: "exclamationmark.bubble")
                        }
                        if let author {
                            Button {
                                service.block(author)
                            } label: {
                                Label(L("\(name) ausblenden", "Hide \(name)"), systemImage: "eye.slash")
                            }
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Theme.muted)
                        .frame(width: 32, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(L("Optionen", "Options"))
            }
        }
    }

    private func composer(_ crew: Crew, service: CrewService) -> some View {
        let empty = draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return VStack(spacing: 6) {
            if let problem {
                Text(problem)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.ember)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack(spacing: 8) {
                TextField(L("Kommentar", "Comment"), text: $draft, axis: .vertical)
                    .lineLimit(1...4)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.track))
                    .onChange(of: draft) { _, new in
                        problem = nil
                        if new.count > CrewNameFilter.maxTextLength {
                            draft = String(new.prefix(CrewNameFilter.maxTextLength))
                        }
                    }
                Button {
                    send(crew, service: service)
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundStyle(Theme.onAccent)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(Theme.ember))
                }
                .buttonStyle(.plain)
                .disabled(empty || sending)
                .opacity(empty || sending ? 0.4 : 1)
                .accessibilityLabel(L("Senden", "Send"))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Theme.bg)
    }

    private func send(_ crew: Crew, service: CrewService) {
        guard CrewNameFilter.isTextAllowed(draft) else {
            problem = L("Dieser Kommentar geht so nicht raus.", "This comment can't be posted like that.")
            return
        }
        sending = true
        let text = draft
        Task {
            if await service.comment(text, on: itemID, in: crew) {
                Haptics.tap()
                draft = ""
            } else {
                problem = L("Senden hat nicht geklappt. Prüfe deine Verbindung.", "Sending didn't work. Check your connection.")
            }
            sending = false
        }
    }
}
