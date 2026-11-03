//
//  CrewChallengeViews.swift
//
//  Eigene Challenges in der Crew (Design D, Joshi, 02./03.11.2026): Editor „Neue Challenge“ und die Karte im
//  Crew-Fenster. Was zählt: Trainings, Sätze, Cardio, Früh dran, Rekorde, Volumen. Für wen: nur ich, ganze Crew
//  oder Duell. Jeder rechnet seinen Stand auf dem eigenen iPhone, die Crew sieht nur die Zahl.
//

import SwiftUI

// MARK: Editor

struct CrewChallengeEditor: View {
    let crewID: String

    private enum Span: String, CaseIterable, Identifiable {
        case week, twoWeeks, month, custom

        var id: String { rawValue }

        var title: String {
            switch self {
            case .week: return L("1 Woche", "1 week")
            case .twoWeeks: return L("2 Wochen", "2 weeks")
            case .month: return L("Monat", "Month")
            case .custom: return L("Eigene", "Custom")
            }
        }
    }

    @Environment(\.dismiss) private var dismiss
    @State private var metric: CrewChallengeMetric = .trainings
    @State private var target = CrewChallengeMetric.trainings.defaultTarget
    @State private var audience: CrewChallengeAudience = .crew
    @State private var opponentID: String?
    @State private var span: Span = .twoWeeks
    @State private var customEnd = Calendar.current.date(byAdding: .day, value: 10, to: .now) ?? .now
    @State private var name = ""
    @State private var sending = false
    @State private var problem: String?

    var body: some View {
        let service = CrewService.shared
        let crew = service.crews.first { $0.id == crewID }
        let others = (crew?.members ?? []).filter { $0.id != service.myID && !service.blocked.contains($0.id) }
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    section(L("Was zählt?", "What counts?")) {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                            ForEach(CrewChallengeMetric.allCases) { option in
                                metricTile(option)
                            }
                        }
                    }

                    section(L("Für wen?", "For whom?")) {
                        HStack(spacing: 8) {
                            ForEach(CrewChallengeAudience.allCases) { option in
                                chip(option.title, selected: audience == option, disabled: option == .duel && others.isEmpty) {
                                    audience = option
                                    if option == .duel, opponentID == nil { opponentID = others.first?.id }
                                }
                            }
                        }
                        if audience == .duel {
                            ScrollView(.horizontal) {
                                HStack(spacing: 8) {
                                    ForEach(others) { member in
                                        chip(L("gegen \(member.name)", "vs \(member.name)"), selected: opponentID == member.id) {
                                            opponentID = member.id
                                        }
                                    }
                                }
                            }
                            .scrollIndicators(.hidden)
                        }
                    }

                    if audience != .duel {
                        section(L("Ziel", "Goal")) {
                            targetStepper
                        }
                    }

                    section(L("Zeitraum", "Period")) {
                        HStack(spacing: 8) {
                            ForEach(Span.allCases) { option in
                                chip(option.title, selected: span == option) { span = option }
                            }
                        }
                        if span == .custom {
                            DatePicker(L("Bis", "Until"), selection: $customEnd,
                                       in: (Calendar.current.date(byAdding: .day, value: 1, to: .now) ?? .now)...(Calendar.current.date(byAdding: .day, value: 90, to: .now) ?? .now),
                                       displayedComponents: .date)
                                .font(.system(size: 15, weight: .semibold))
                                .tint(Theme.ember)
                        }
                        Text(L("Bis \(Fmt.longDay(lastDay))", "Until \(Fmt.longDay(lastDay))"))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                    }

                    section(L("Name (freiwillig)", "Name (optional)")) {
                        TextField(placeholderTitle(crew: crew), text: $name)
                            .font(.system(size: 15, weight: .semibold))
                            .padding(.horizontal, 14)
                            .frame(minHeight: 48)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.track))
                            .onChange(of: name) { _, new in
                                problem = nil
                                if new.count > CrewService.maxChallengeTitle {
                                    name = String(new.prefix(CrewService.maxChallengeTitle))
                                }
                            }
                    }

                    Text(problem ?? footnote)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(problem == nil ? Theme.muted : Theme.ember)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
            }
            .background(Theme.bg)
            .navigationTitle(L("Neue Challenge", "New challenge"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Abbrechen", "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Starten", "Start")) {
                        start(crew, service: service)
                    }
                    .fontWeight(.heavy)
                    .tint(Theme.ember)
                    .disabled(crew == nil || sending || (audience == .duel && opponentID == nil))
                }
            }
        }
    }

    // MARK: Bausteine

    private func section<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Theme.muted)
            content()
        }
    }

    private func metricTile(_ option: CrewChallengeMetric) -> some View {
        let selected = metric == option
        return Button {
            Haptics.tap()
            metric = option
            target = option.defaultTarget
        } label: {
            VStack(spacing: 3) {
                Text(option.title)
                    .font(.system(size: 14, weight: .heavy))
                    .foregroundStyle(selected ? Theme.ember : Theme.fg)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(option.detail)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(selected ? Theme.emberSoft : Theme.track))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(selected ? Theme.ember : Color.clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private func chip(_ title: String, selected: Bool, disabled: Bool = false, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Text(title)
                .font(.system(size: 13, weight: .heavy))
                .foregroundStyle(selected ? Theme.onAccent : Theme.fg)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Capsule().fill(selected ? Theme.ember : Theme.track))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.4 : 1)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private var targetStepper: some View {
        HStack {
            stepButton("minus", label: L("Weniger", "Less")) {
                target = max(metric.step, target - metric.step)
            }
            Spacer()
            VStack(spacing: 2) {
                Text(Fmt.int(target))
                    .font(AppFont.number(34))
                    .foregroundStyle(Theme.fg)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text(unitLine)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            .accessibilityElement(children: .combine)
            Spacer()
            stepButton("plus", label: L("Mehr", "More")) {
                target = min(100_000, target + metric.step)
            }
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.track))
    }

    private func stepButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            withAnimation(.snappy) { action() }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .heavy))
                .foregroundStyle(Theme.fg)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Theme.trackStrong))
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(label)
    }

    private var unitLine: String {
        let unit: String = {
            switch metric {
            case .trainings: return L("Trainings", "workouts")
            case .sets: return L("Sätze", "sets")
            case .cardio: return L("Minuten Cardio", "minutes of cardio")
            case .early: return L("Trainings vor 8 Uhr", "workouts before 8 am")
            case .records: return L("Rekorde", "records")
            case .volume: return L("Tonnen", "tonnes")
            }
        }()
        return audience == .crew ? unit + " " + L("zusammen", "together") : unit
    }

    private var footnote: String {
        switch audience {
        case .solo: return L("Sieht nur du. Steht trotzdem in der Crew, damit du sie im Blick hast.", "Only you see it. It still lives in the crew so you keep it in view.")
        case .crew: return L("Jeder trägt bei, was er schafft. Die Crew sieht nur die Zahl, nicht einzelne Trainings.", "Everyone adds what they can. The crew only sees the number, not single workouts.")
        case .duel: return L("Wer am Ende mehr hat, gewinnt. Die Crew sieht das Duell mit.", "Whoever has more at the end wins. The crew can see the duel.")
        }
    }

    // MARK: Zeitraum und Start

    /// Erster Moment nach dem letzten Tag.
    private var end: Date {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        switch span {
        case .week: return calendar.date(byAdding: .day, value: 7, to: today) ?? today
        case .twoWeeks: return calendar.date(byAdding: .day, value: 14, to: today) ?? today
        case .month: return calendar.dateInterval(of: .month, for: .now)?.end ?? today
        case .custom:
            let day = calendar.startOfDay(for: customEnd)
            return calendar.date(byAdding: .day, value: 1, to: day) ?? day
        }
    }

    private var lastDay: Date {
        end.addingTimeInterval(-1)
    }

    private func placeholderTitle(crew: Crew?) -> String {
        if audience == .duel {
            let opponent = crew?.members.first { $0.id == opponentID }?.name ?? ""
            return L("Mehr \(metric.title): Du gegen \(opponent)", "More \(metric.title.lowercased()): you vs \(opponent)")
        }
        return metric.phrase(target)
    }

    private func start(_ crew: Crew?, service: CrewService) {
        guard let crew else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty, !CrewNameFilter.isTextAllowed(trimmed) {
            problem = L("Dieser Name geht so nicht.", "This name can't be used.")
            return
        }
        let title = trimmed.isEmpty && audience == .duel ? placeholderTitle(crew: crew) : trimmed
        sending = true
        Task {
            let created = await service.create(metric: metric, target: target, audience: audience,
                                               opponentID: opponentID, title: title, end: end, in: crew)
            sending = false
            if created {
                Haptics.success()
                dismiss()
            } else {
                problem = L("Die Challenge konnte nicht starten. Prüfe deine Verbindung.", "Couldn't start the challenge. Check your connection.")
            }
        }
    }
}

// MARK: Karte

struct CrewChallengeCard: View {
    let challenge: CrewChallenge
    let crew: Crew
    let service: CrewService

    @State private var confirmEnd = false

    var body: some View {
        let running = challenge.end > .now
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(kicker(running: running))
                    .font(.system(size: 11, weight: .heavy))
                    .tracking(0.8)
                    .foregroundStyle(accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                if challenge.startedByID != service.myID {
                    Text(L("von \(challenge.startedBy)", "by \(challenge.startedBy)"))
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }
                if service.canEnd(challenge, in: crew) {
                    Menu {
                        Button(role: .destructive) {
                            confirmEnd = true
                        } label: {
                            Label(running ? L("Challenge beenden", "End challenge") : L("Entfernen", "Remove"), systemImage: "xmark.circle")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Theme.muted)
                            .frame(width: 32, height: 32)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel(L("Optionen", "Options"))
                }
            }
            Text(challenge.title)
                .font(.system(size: 17, weight: .heavy))
                .foregroundStyle(Theme.fg)
                .fixedSize(horizontal: false, vertical: true)
            content(running: running)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: 14)
        .confirmationDialog(L("Challenge für alle beenden?", "End challenge for everyone?"), isPresented: $confirmEnd, titleVisibility: .visible) {
            Button(L("Beenden", "End"), role: .destructive) {
                Task { await service.endEarly(challenge, in: crew) }
            }
            Button(L("Abbrechen", "Cancel"), role: .cancel) {}
        }
    }

    private var accent: Color {
        switch challenge.audience {
        case .crew: return Theme.ember
        case .duel: return Theme.xp
        case .solo: return Theme.data
        }
    }

    private func kicker(running: Bool) -> String {
        let kind: String
        switch challenge.audience {
        case .crew: kind = L("CREW", "CREW")
        case .solo: kind = L("NUR FÜR DICH", "JUST FOR YOU")
        case .duel:
            let opponent = challenge.opponentID == service.myID ? challenge.startedBy : name(challenge.opponentID)
            let involved = challenge.involves(service.myID)
            kind = involved ? L("DUELL · DU GEGEN \(opponent.uppercased())", "DUEL · YOU VS \(opponent.uppercased())")
                            : L("DUELL", "DUEL")
        }
        guard running else { return kind + " · " + L("VORBEI", "OVER") }
        let days = Int(ceil(challenge.end.timeIntervalSinceNow / 86_400))
        let left = days <= 1 ? L("LETZTER TAG", "LAST DAY") : L("NOCH \(days) TAGE", "\(days) DAYS LEFT")
        return kind + " · " + left
    }

    private func name(_ id: String?) -> String {
        guard let id else { return L("Mitglied", "Member") }
        if id == service.myID { return L("Du", "You") }
        return crew.members.first { $0.id == id }?.name ?? L("Mitglied", "Member")
    }

    @ViewBuilder
    private func content(running: Bool) -> some View {
        if challenge.metric == nil {
            // Alte Vorlage
            let progress = crew.progress(of: challenge)
            ProgressBar(value: Double(progress.done) / Double(max(progress.target, 1)), color: accent, height: 8)
            Text("\(min(progress.done, progress.target)) / \(progress.target)")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(progress.done >= progress.target ? Theme.data : Theme.muted)
        } else if let metric = challenge.metric {
            let values = crew.values(of: challenge)
            switch challenge.audience {
            case .crew, .solo:
                let total = challenge.audience == .solo ? (values[service.myID ?? ""] ?? 0) : values.values.reduce(0, +)
                let reached = total >= challenge.target
                ProgressBar(value: total / max(challenge.target, 1), color: accent, height: 8)
                HStack {
                    Text("\(metric.display(min(total, challenge.target))) / \(metric.display(challenge.target))")
                        .foregroundStyle(reached ? Theme.data : Theme.fg)
                    Spacer()
                    if challenge.audience == .crew {
                        Text(L("Du: \(metric.display(values[service.myID ?? ""] ?? 0)) · \(values.count) dabei",
                               "You: \(metric.display(values[service.myID ?? ""] ?? 0)) · \(values.count) in"))
                            .foregroundStyle(Theme.muted)
                    }
                }
                .font(.system(size: 13, weight: .bold))
                .monospacedDigit()
                if reached {
                    Text(L("Geschafft.", "Done."))
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundStyle(Theme.data)
                }
            case .duel:
                let leftID = challenge.startedByID
                let rightID = challenge.opponentID
                let left = values[leftID ?? ""] ?? 0
                let right = values[rightID ?? ""] ?? 0
                let top = max(left, right, 1)
                duelRow(name(leftID), value: left, top: top, metric: metric, leading: left >= right && left > 0)
                duelRow(name(rightID), value: right, top: top, metric: metric, leading: right >= left && right > 0)
                if !running, left != right {
                    Text(L("\(left > right ? name(leftID) : name(rightID)) hat gewonnen.", "\(left > right ? name(leftID) : name(rightID)) won."))
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundStyle(accent)
                }
            }
        }
    }

    private func duelRow(_ name: String, value: Double, top: Double, metric: CrewChallengeMetric, leading: Bool) -> some View {
        HStack(spacing: 10) {
            Text(name)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Theme.fg)
                .frame(width: 64, alignment: .leading)
                .lineLimit(1)
            ProgressBar(value: value / top, color: leading ? accent : Theme.trackStrong, height: 8)
            Text(metric.display(value))
                .font(.system(size: 13, weight: .heavy))
                .foregroundStyle(Theme.fg)
                .monospacedDigit()
                .frame(minWidth: 52, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
    }
}
