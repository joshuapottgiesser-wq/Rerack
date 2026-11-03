//
//  CrewModel.swift
//
//  Werte und Regeln der Crew (Freundesgruppe, Joshi, 02.11.2026). Hier steht, was das Lagerfeuer, der leise Feed
//  und die Challenges rechnen. Der Transport über CloudKit liegt in `CrewService`.
//
//  Leitplanken aus dem Konzept: Vergleich nur relativ zum eigenen Wochenziel, Pause ist kein Versagen, keine Gewichte,
//  keine Übungen, keine Uhrzeiten, kein Freitext außer Namen. Einträge werden aus dem Verlauf abgeleitet statt beim
//  Training verschickt: Ein Training ohne Netz taucht so später von selbst auf, und ein gelöschtes verschwindet wieder.
//

import CloudKit
import Foundation

enum CrewEventKind: String {
    case trained, goal, record, comeback
}

/// Eine Person in der Crew. Werte kommen von fremden iPhones, deshalb werden sie beim Lesen begrenzt.
struct CrewMember: Identifiable, Equatable {
    let id: String
    var name: String
    var goal: Int
    var done: Int
    /// Woche, zu der `done` gehört. Ist sie vorbei, zählt `done` als 0.
    var weekKey: String
    var streak: Int
    var inComeback: Bool
    var lastTrained: Date?
    var joinedAt: Date
    /// Trainiert gerade, seit wann. Nur gesetzt, wenn die Person „Zeigen, wenn ich trainiere“ eingeschaltet hat.
    var liveSince: Date? = nil

    /// Gilt höchstens 4 Stunden, damit ein vergessenes Training nicht ewig „im Gym“ anzeigt.
    func isLive(now: Date = .now) -> Bool {
        guard let liveSince else { return false }
        return now.timeIntervalSince(liveSince) < TrainingSession.maxDuration
    }
}

/// Ein Eintrag im leisen Feed. `day` ist nur der Tag, damit niemand ablesen kann, wann jemand im Gym war.
struct CrewEvent: Identifiable, Equatable {
    let id: String
    var memberID: String
    var kind: CrewEventKind
    var day: Date
    var count: Int
}

enum CrewChallengeTemplate: String, CaseIterable, Identifiable {
    case everyoneGoal, togetherSessions

    var id: String { rawValue }

    var title: String {
        switch self {
        case .everyoneGoal: return L("Alle schaffen ihr Wochenziel", "Everyone hits their weekly goal")
        case .togetherSessions: return L("Zwei Wochen gemeinsam dranbleiben", "Two weeks of showing up together")
        }
    }

    var detail: String {
        switch self {
        case .everyoneGoal: return L("Bis Sonntag, jeder mit seinem eigenen Ziel.", "Until Sunday, everyone with their own goal.")
        case .togetherSessions: return L("Zusammen so viele Trainings wie eure Wochenziele in zwei Wochen.", "As many workouts together as your weekly goals add up to over two weeks.")
        }
    }

    /// Letzter Moment der Challenge, wenn sie jetzt startet.
    func end(from start: Date, calendar: Calendar) -> Date {
        switch self {
        case .everyoneGoal:
            return calendar.dateInterval(of: .weekOfYear, for: start)?.end ?? start.addingTimeInterval(7 * 86_400)
        case .togetherSessions:
            return calendar.date(byAdding: .day, value: 14, to: start) ?? start.addingTimeInterval(14 * 86_400)
        }
    }
}

struct CrewChallenge: Identifiable, Equatable {
    let id: String
    var template: CrewChallengeTemplate
    var start: Date
    var end: Date
    var startedBy: String
}

/// Eine Crew samt allem, was gerade bekannt ist.
struct Crew: Identifiable {
    let zoneID: CKRecordZone.ID
    /// Gegründet auf diesem iPhone: Daten liegen in der eigenen privaten Datenbank.
    let isOwner: Bool
    let share: CKShare
    var name: String
    var members: [CrewMember]
    var events: [CrewEvent]
    var challenges: [CrewChallenge]

    var id: String { zoneID.ownerName + "/" + zoneID.zoneName }
    var shareURL: URL? { share.url }

    static let pauseDays = 14

    /// Macht gerade Pause: Zählt nicht gegen die Crew.
    func isPausing(_ member: CrewMember, now: Date = .now) -> Bool {
        guard let last = member.lastTrained else { return now.timeIntervalSince(member.joinedAt) > Double(Self.pauseDays) * 86_400 }
        return now.timeIntervalSince(last) > Double(Self.pauseDays) * 86_400
    }

    func doneThisWeek(_ member: CrewMember, weekKey: String) -> Int {
        member.weekKey == weekKey ? member.done : 0
    }

    /// Lagerfeuer: Trainings dieser Woche gegen die Summe aller Wochenziele. Wer pausiert, ist nicht Teil des Ziels.
    func campfire(weekKey: String, now: Date = .now) -> (done: Int, target: Int) {
        let active = members.filter { !isPausing($0, now: now) || doneThisWeek($0, weekKey: weekKey) > 0 }
        let target = active.reduce(0) { $0 + $1.goal }
        let done = active.reduce(0) { $0 + min(doneThisWeek($1, weekKey: weekKey), $1.goal) }
        return (done, target)
    }

    /// Stand einer Challenge, nur aus den Feed-Einträgen, damit er auch nach Wochenende stimmt.
    func progress(of challenge: CrewChallenge, now: Date = .now) -> (done: Int, target: Int) {
        let window = events.filter { $0.day >= Calendar.current.startOfDay(for: challenge.start) && $0.day < challenge.end }
        let active = members.filter { !isPausing($0, now: now) }
        switch challenge.template {
        case .everyoneGoal:
            let reached = Set(window.filter { $0.kind == .goal }.map(\.memberID))
            return (active.filter { reached.contains($0.id) }.count, max(active.count, 1))
        case .togetherSessions:
            return (window.filter { $0.kind == .trained }.count, max(active.reduce(0) { $0 + $1.goal } * 2, 1))
        }
    }

    /// Laufende Challenge, sonst die zuletzt beendete der letzten 7 Tage.
    func currentChallenge(now: Date = .now) -> CrewChallenge? {
        let sorted = challenges.sorted { $0.start > $1.start }
        if let running = sorted.first(where: { $0.end > now }) { return running }
        return sorted.first { now.timeIntervalSince($0.end) < 7 * 86_400 }
    }
}

/// Eigener Stand, einmal aus dem Verlauf berechnet und für alle Crews gleich.
struct CrewProgress {
    static let eventRetentionDays = 30

    let goal: Int
    let done: Int
    let weekKey: String
    let streak: Int
    let inComeback: Bool
    let lastTrained: Date?
    private let engine: ProgressEngine

    init(engine: ProgressEngine) {
        self.engine = engine
        goal = engine.weeklyGoal
        done = engine.fullTrainingsThisWeek
        weekKey = Self.weekKey(engine.now, calendar: engine.calendar)
        streak = engine.streakWeeks
        inComeback = engine.comeback != nil
        lastTrained = Self.fullDays(engine).last
    }

    static func weekKey(_ date: Date = .now, calendar: Calendar = ProgressEngine.makeCalendar()) -> String {
        let parts = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return "\(parts.yearForWeekOfYear ?? 0)-W\(parts.weekOfYear ?? 0)"
    }

    /// Tage mit vollem Training, aufsteigend, ohne Importe. Das sind dieselben Trainings wie beim Wochenziel.
    private static func fullDays(_ engine: ProgressEngine) -> [Date] {
        let days = engine.snapshots
            .filter { $0.doneSetCount >= XP.minSetsForWorkout && !$0.fromStrong }
            .map { engine.calendar.startOfDay(for: $0.startedAt) }
        return Array(Set(days)).sorted()
    }

    /// Alle Feed-Einträge, die es für diese Person gerade geben soll. Jeder hat eine feste ID,
    /// damit `CrewService` nur Unterschiede schreibt.
    func events(memberID: String, since: Date) -> [CrewEvent] {
        let calendar = engine.calendar
        let oldest = max(calendar.startOfDay(for: since),
                         engine.now.addingTimeInterval(-Double(Self.eventRetentionDays) * 86_400))
        let days = Self.fullDays(engine)
        var result: [CrewEvent] = []

        func add(_ kind: CrewEventKind, _ day: Date, count: Int = 1) {
            guard day >= oldest else { return }
            let parts = calendar.dateComponents([.year, .month, .day], from: day)
            let key = "\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)"
            result.append(CrewEvent(id: "ev-\(kind.rawValue)-\(key)-\(memberID)", memberID: memberID, kind: kind, day: day, count: count))
        }

        var previous: Date?
        for day in days {
            add(.trained, day)
            if let previous, day.timeIntervalSince(previous) >= Double(Crew.pauseDays) * 86_400 {
                add(.comeback, day)
            }
            previous = day
        }

        // Wochenziel: am Tag des letzten nötigen Trainings dieser Woche.
        var byWeek: [Date: [Date]] = [:]
        for day in days {
            byWeek[engine.weekStart(day), default: []].append(day)
        }
        for weekDays in byWeek.values where weekDays.count >= engine.weeklyGoal {
            add(.goal, weekDays[engine.weeklyGoal - 1])
        }

        // Rekorde: nur die Anzahl pro Tag, keine Übung und kein Gewicht.
        var records: [Date: Int] = [:]
        for record in engine.recordDates where record.date >= oldest {
            records[calendar.startOfDay(for: record.date), default: 0] += 1
        }
        for (day, count) in records {
            add(.record, day, count: count)
        }
        return result
    }
}

/// Namen sind der einzige Freitext in der Crew (Apple-Richtlinie 1.2). Einfache Wortliste, vor dem App-Store-Start erweitern.
enum CrewNameFilter {
    static let maxLength = 20
    private static let blocked = ["arsch", "fick", "fuck", "nazi", "hitler", "hure", "nutte", "wichser", "fotze",
                                  "bitch", "shit", "cunt", "dick", "penis", "porn", "slut", "whore"]

    static func clean(_ name: String) -> String {
        String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxLength))
    }

    static func isAllowed(_ name: String) -> Bool {
        let cleaned = clean(name).lowercased()
        return !cleaned.isEmpty && !blocked.contains { cleaned.contains($0) }
    }

    /// Für Namen von anderen iPhones.
    static func display(_ name: String, fallback: String) -> String {
        isAllowed(name) ? clean(name) : fallback
    }

    /// Freitext (Chat, später Kommentare): höchstens `maxTextLength` Zeichen, keine Wörter aus der Liste.
    static let maxTextLength = 200

    static func cleanText(_ text: String) -> String {
        String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxTextLength))
    }

    static func isTextAllowed(_ text: String) -> Bool {
        let cleaned = cleanText(text).lowercased()
        return !cleaned.isEmpty && !blocked.contains { cleaned.contains($0) }
    }
}
