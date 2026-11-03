//
//  ProgressEngine.swift
//
//  Herzstück der Spiellogik. Rechnet aus allen abgeschlossenen Trainings alles nach, was die App
//  anzeigt: XP und Level (`XPLedger`), Pausen und Comeback, Wochen-Quests, Streak, Rekorde,
//  Volumen, Kraftkurven und Kalender. Es wird nichts davon gespeichert, alles kommt aus dem Verlauf.
//  Reihenfolge in dieser Datei: Rekorde → Kopien der Trainings → Hilfstypen → XP-Regeln → Comeback →
//  Quests → XPLedger → ProgressEngine → RecordRecalculator.
//

import Foundation

/// Merkt sich Bestwerte pro Übung und erkennt neue Rekorde.
/// Rekord = mehr Wiederholungen bei gleichem Gewicht oder ein neues Maximalgewicht.
///
/// Getrennte Seiten (Joshi, 28.10.2026): Jede Seite hat eigene Bestwerte unter `Name|L` und `Name|R`.
/// Ein Satz mit beiden Seiten zusammen zählt für beide Seiten. Wer also aus Strong importiert oder bisher
/// zusammen trainiert hat, startet mit getrennten Seiten nicht bei null, sondern beide Seiten haben
/// denselben Stand und entwickeln sich danach getrennt. Ein Satz mit getrennten Seiten ist ein Rekord,
/// wenn mindestens eine Seite ihren Bestwert schlägt (zählt als ein Rekord, wie ein normaler Satz).
struct RecordBook {
    private var maxWeights: [String: Double] = [:]
    private var repsTable: [String: [Double: Int]] = [:]

    init() {}

    init(workouts: [Workout], excluding excluded: Workout? = nil) {
        let sorted = workouts
            .filter { $0.finishedAt != nil && $0 !== excluded }
            .sorted { $0.startedAt < $1.startedAt }
        for workout in sorted {
            for item in workout.items {
                for set in item.doneSets {
                    register(name: item.name, set.side)
                }
            }
        }
    }

    enum Side: String {
        case left = "L", right = "R"
    }

    static func key(_ name: String, _ side: Side) -> String {
        name + "|" + side.rawValue
    }

    /// Wäre dieser Satz ein Rekord? Bei getrennten Seiten pro Seite geprüft.
    func isRecord(name: String, _ sides: SetSides) -> Bool {
        guard sides.isSplit else { return isRecord(name: name, weight: sides.weight, reps: sides.reps) }
        return isRecord(name: Self.key(name, .left), weight: sides.left.weight, reps: sides.left.reps)
            || isRecord(name: Self.key(name, .right), weight: sides.right.weight, reps: sides.right.reps)
    }

    /// Rekord-Prüfung für eine einzelne Seite (für den Hinweis im Lift-Fenster).
    func isRecord(name: String, side: Side, weight: Double, reps: Int) -> Bool {
        isRecord(name: Self.key(name, side), weight: weight, reps: reps)
    }

    func bestReps(name: String, side: Side, weight: Double) -> Int? {
        bestReps(name: Self.key(name, side), weight: weight)
    }

    /// Satz eintragen. Zusammen: zählt für die Übung und für beide Seiten. Getrennt: jede Seite für sich,
    /// und beide Seiten zusätzlich für die Übung, falls man später wieder zusammen trainiert.
    mutating func register(name: String, _ sides: SetSides) {
        if sides.isSplit {
            register(name: Self.key(name, .left), weight: sides.left.weight, reps: sides.left.reps)
            register(name: Self.key(name, .right), weight: sides.right.weight, reps: sides.right.reps)
            register(name: name, weight: sides.left.weight, reps: sides.left.reps)
            register(name: name, weight: sides.right.weight, reps: sides.right.reps)
        } else {
            register(name: name, weight: sides.weight, reps: sides.reps)
            register(name: Self.key(name, .left), weight: sides.weight, reps: sides.reps)
            register(name: Self.key(name, .right), weight: sides.weight, reps: sides.reps)
        }
    }

    /// Gewichte werden vor dem Vergleich auf 0,25 kg gerundet (Q7 aus dem Code-Review). Sonst zählen
    /// z. B. umgerechnete lbs-Werte aus dem Strong-Import (61,23 kg und 61,24 kg) als verschiedene Gewichte,
    /// und „mehr Wiederholungen bei gleichem Gewicht“ würde nie greifen.
    static func key(_ weight: Double) -> Double {
        (weight * 4).rounded() / 4
    }

    // Die allererste Eintragung einer Übung ist nie ein Rekord (es gibt noch nichts zu schlagen).
    func isRecord(name: String, weight: Double, reps: Int) -> Bool {
        guard let currentMax = maxWeights[name], reps > 0 else { return false }
        let w = Self.key(weight)
        if w > currentMax { return true }
        if let best = repsTable[name]?[w] { return reps > best }
        return false
    }

    func bestReps(name: String, weight: Double) -> Int? {
        repsTable[name]?[Self.key(weight)]
    }

    mutating func register(name: String, weight: Double, reps: Int) {
        let w = Self.key(weight)
        maxWeights[name] = max(maxWeights[name] ?? 0, w)
        repsTable[name, default: [:]][w] = max(repsTable[name]?[w] ?? 0, reps)
    }
}

/// Kopie eines Trainings als einfache Werte. Jeder Zugriff auf ein SwiftData-Feld geht durch die
/// Datenbank-Schicht und ist vergleichsweise teuer. Bei Hunderten Trainings mit Tausenden Sätzen summiert
/// sich das (gemessen am 26.10.2026: 537 ms für 336 Trainings). Deshalb liest die Engine jedes Training
/// genau einmal und rechnet danach nur noch mit diesen Kopien.
struct SetSnapshot {
    /// Werte des Satzes, bei getrennten Seiten beide Seiten.
    let side: SetSides
    let completedAt: Date?

    /// Gewicht (links bzw. beide Seiten). Für Prüfungen wie „Übung mit Gewicht“.
    var weight: Double { side.weight }

    /// Geschätztes Maximalgewicht (Epley-Formel), wie `SetEntry.e1RM`.
    var e1RM: Double { side.e1RM }
}

struct ItemSnapshot {
    let name: String
    let muscle: String
    /// Nur erledigte Sätze, in Satz-Reihenfolge.
    let doneSets: [SetSnapshot]
}

struct WorkoutSnapshot {
    /// Speicheradresse des Trainings-Objekts, für `xp(for:)`. `var`, weil `ProgressCache` sie bei einer
    /// wiederverwendeten Kopie auf das aktuelle Objekt setzt.
    var id: ObjectIdentifier
    let startedAt: Date
    /// Für den Crew-Feed (Name und Dauer des Trainings).
    let title: String
    let finishedAt: Date?
    /// Übungen in Trainings-Reihenfolge.
    let items: [ItemSnapshot]
    let doneSetCount: Int
    let volume: Double
    /// Aus Strong importiert. Rerack-eigene Abzeichen (Früher Vogel, Jahresringe, Jahrestag) zählen nur
    /// Trainings in Rerack (Joshi, 29.10.2026). Eigene Sicherungen (`backup`) zählen als Rerack.
    let fromStrong: Bool

    init(_ workout: Workout) {
        id = ObjectIdentifier(workout)
        startedAt = workout.startedAt
        title = workout.title
        finishedAt = workout.finishedAt
        fromStrong = workout.importSource == StrongImport.sourceTag
        var built: [(order: Int, item: ItemSnapshot)] = []
        var count = 0
        var total = 0.0
        for item in workout.items {
            var sets: [(index: Int, set: SetSnapshot)] = []
            for set in item.sets where set.done {
                let copy = SetSnapshot(side: set.side, completedAt: set.completedAt)
                sets.append((set.index, copy))
                total += copy.side.volume
            }
            count += sets.count
            let ordered = sets.sorted { $0.index < $1.index }.map(\.set)
            built.append((item.order, ItemSnapshot(name: item.name, muscle: item.muscle, doneSets: ordered)))
        }
        items = built.sorted { $0.order < $1.order }.map(\.item)
        doneSetCount = count
        volume = total
    }
}

struct WeekValue: Identifiable {
    let weekStart: Date
    let value: Double
    var id: Date { weekStart }
}

struct Quest: Identifiable {
    let id: String
    let title: String
    let xp: Int
    let done: Bool
    /// Fortschritt in dieser Woche, z. B. 4 von 6 Sätzen.
    let progress: Int
    let target: Int
    /// Nicht mehr zu schaffen (z. B. „Früher Start“ ab Donnerstag).
    var expired = false
}

struct Plateau {
    let exercise: String
    let weeks: Int
    let value: Double
}

/// XP-Regeln (festgelegt am 25.10.2026). Erscheinen zählt mehr als Stärke oder Masse.
enum XP {
    static let perSet = 5
    static let maxSetsPerWorkout = 25
    static let perWorkout = 100
    /// Ab so vielen erledigten Sätzen zählt ein Training als volles Training.
    static let minSetsForWorkout = 3
    static let perRecord = 25
    static let maxRecordsPerWorkout = 2
    static let weeklyGoal = 250
    /// Faktor für Muscle Memory nach einer längeren Pause.
    static let muscleMemoryFactor = 2

    /// XP, die ein Level kostet.
    static func cost(ofLevel level: Int) -> Int {
        800 + 200 * (level - 1)
    }

    /// Gesamt-XP, ab denen ein Level beginnt (Level 1 = 0 XP).
    static func threshold(ofLevel level: Int) -> Int {
        let n = max(level, 1) - 1
        return 800 * n + 100 * n * (n - 1)
    }

    // Zieht so lange die Kosten des jeweiligen Levels ab, bis der Rest nicht mehr reicht.
    // `into` = XP im aktuellen Level, `needed` = was dieses Level insgesamt kostet.
    static func level(for totalXP: Int) -> (level: Int, into: Int, needed: Int) {
        var level = 1
        var rest = totalXP
        while rest >= cost(ofLevel: level) {
            rest -= cost(ofLevel: level)
            level += 1
        }
        return (level, rest, cost(ofLevel: level))
    }
}

/// Pausen-Regeln: Die ersten 14 Tage ohne Training kosten nichts, danach −1 Level
/// pro weitere volle 14 Tage, höchstens −3 Level. Die Bestmarke bleibt immer erhalten.
enum Comeback {
    static let freeDays = 14
    static let daysPerLevel = 14
    static let maxLevelLoss = 3

    /// Level-Verlust für eine Pause von `pauseDays` Tagen ohne Training.
    static func levelLoss(pauseDays: Int) -> Int {
        guard pauseDays > freeDays else { return 0 }
        return min(maxLevelLoss, (pauseDays - freeDays) / daysPerLevel)
    }

    /// Höchstens so viele Wochen soll der Rückweg zur Bestmarke dauern, wenn man das Wochenziel schafft
    /// (Option B, entschieden am 25.10.2026).
    static let maxWeeksBack = 8
    /// Angenommene Sätze pro Training für den Deckel (übliches Training).
    static let typicalSets = 15

    /// XP einer normalen Woche mit erreichtem Wochenziel, ohne Rekorde und Quests.
    static func typicalWeekXP(weeklyGoal: Int) -> Int {
        max(1, weeklyGoal) * (XP.perWorkout + typicalSets * XP.perSet) + XP.weeklyGoal
    }

    /// Mehr XP darf eine Pause nie kosten. Mit Muscle Memory ist man dann nach höchstens
    /// `maxWeeksBack` Wochen zurück. Bei Wochenziel 3: 8 × 2 × 775 = 12.400 XP.
    /// Bis etwa Level 20 greift der Deckel nicht, darüber verliert man weniger Level.
    static func maxXPLoss(weeklyGoal: Int) -> Int {
        maxWeeksBack * XP.muscleMemoryFactor * typicalWeekXP(weeklyGoal: weeklyGoal)
    }

    /// Zieht Level ab. Der Fortschritt innerhalb des Levels bleibt so weit wie möglich erhalten.
    /// Der Verlust ist auf `maxXPLoss` gedeckelt.
    // Beispiel: 3 Level Verlust ab Level 20 mit 40 % Fortschritt → Level 17 mit (möglichst) 40 % Fortschritt.
    // Ist das mehr als der Deckel `maxXPLoss`, wird nur bis zum Deckel abgezogen.
    static func apply(loss: Int, to xp: Int, maxXPLoss: Int) -> Int {
        guard loss > 0 else { return xp }
        let current = XP.level(for: xp)
        let target = max(1, current.level - loss)
        guard target < current.level else { return xp }
        let dropped = XP.threshold(ofLevel: target) + min(current.into, XP.cost(ofLevel: target) - 1)
        let result = max(dropped, xp - maxXPLoss)
        // Kein XP-Verlust ohne Level-Verlust, sonst gäbe es keinen Comeback-Bonus dafür.
        return XP.level(for: result).level < current.level ? result : xp
    }
}

/// Eine Zeile in der XP-Aufschlüsselung eines Trainings.
struct XPLine: Identifiable {
    let id: String
    let title: String
    let xp: Int
}

/// XP, die ein einzelnes Training gebracht hat.
struct WorkoutXP {
    let lines: [XPLine]
    /// Summe ohne Muscle Memory.
    let subtotal: Int
    let multiplier: Int
    /// Level direkt vor dem Training (nach einem möglichen Pausen-Abzug).
    let levelBefore: Int
    let levelAfter: Int
    /// Bestmarke vor dem Training.
    let bestLevel: Int

    var total: Int { subtotal * multiplier }
}

/// Was in einer Kalenderwoche bisher passiert ist (für Wochenziel und Quests).
struct WeekProgress {
    var sessions = 0
    var records = 0
    var muscleSets: [String: Int] = [:]
    /// Mindestens ein volles Training von Montag bis Mittwoch (Quest „Früher Start“).
    var earlyStart = false
}

/// Wochen-Quests aus dem Trainingsverlauf (seit 27.10.2026, Joshi). Die Quests außerhalb des Gyms
/// (Cardio, Schritte) stehen in `ActivityQuest` und werden gespeichert statt berechnet.
/// Die alten Platzhalter (Rekord, je 6 Sätze Beine/Rücken/Brust) sind entfernt.
enum QuestPool {
    struct Definition {
        let id: String
        let xp: Int
        let title: () -> String
        /// Aktueller Stand und Ziel, z. B. (0, 1). Erledigt, sobald der Stand das Ziel erreicht.
        let progress: (WeekProgress) -> (current: Int, target: Int)

        func isDone(_ week: WeekProgress) -> Bool {
            let p = progress(week)
            return p.current >= p.target
        }
    }

    /// Früher Start: erstes volles Training bis Mittwoch.
    static let earlyStart = Definition(
        id: "earlyStart", xp: 50,
        title: { L("Erstes Training bis Mittwoch", "First workout by Wednesday") },
        progress: { ($0.earlyStart ? 1 : 0, 1) }
    )

    /// Wochentag-Index (Montag = 0) bis einschließlich dem „Früher Start“ zählt.
    static let earlyStartLastWeekday = 2
    /// So viele Wochen zurück wird geschaut, ob „Früher Start“ zu jemandem passt.
    static let lookbackWeeks = 8

    /// Die Trainings-Quests einer Woche. `previousWeeks` = Wochenstand der `lookbackWeeks` Wochen davor.
    // „Früher Start“ nur für Leute, die in den letzten 8 Wochen schon mal Mo–Mi trainiert haben, sonst
    // bestraft es reine Wochenend-Trainierer. Wer in den 8 Wochen gar nicht trainiert hat (neu oder nach
    // langer Pause), bekommt sie auch, weil man über ihn noch nichts weiß.
    static func quests(previousWeeks: [WeekProgress]) -> [Definition] {
        let trained = previousWeeks.filter { $0.sessions > 0 }
        let fits = trained.isEmpty || trained.contains { $0.earlyStart }
        return fits ? [earlyStart] : []
    }
}

/// Stand des Comebacks nach einer Pause, für Dashboard und Abschluss.
struct ComebackStatus {
    let level: Int
    let bestLevel: Int
    /// Anteil des Rückwegs zur Bestmarke (0…1).
    let progress: Double
    /// Erstes Training nach der Pause. `nil`, solange noch keins stattgefunden hat.
    let startedAt: Date?
    let trainingsDone: Int
    /// Grobe Schätzung, wie viele Trainings noch bis zur Bestmarke fehlen.
    let trainingsLeft: Int
}

/// Rechnet alle XP chronologisch aus dem Verlauf nach. Gespeichert sind nur die erledigten Quests
/// außerhalb des Gyms (`QuestCompletion`), alles andere kommt aus den Trainings.
struct XPLedger {
    private(set) var totalXP = 0
    private(set) var bestLevel = 1
    private(set) var entries: [ObjectIdentifier: WorkoutXP] = [:]
    private(set) var questsDone: [Date: Set<String>] = [:]
    /// XP direkt nach dem letzten Level-Verlust, solange das Comeback läuft.
    private(set) var comebackDropXP: Int?
    private(set) var comebackStart: Date?
    /// Stand jeder Kalenderwoche (Trainings, Rekorde, Sätze pro Muskel), für Quest-Fortschritt.
    private(set) var weekProgress: [Date: WeekProgress] = [:]

    var level: Int { XP.level(for: totalXP).level }

    static func build(workouts: [WorkoutSnapshot], completions: [QuestCompletion] = [],
                      weeklyGoal: Int, calendar: Calendar, now: Date) -> XPLedger {
        var ledger = XPLedger()
        // Gespeicherte Quests (Cardio, Schritte) in zeitlicher Reihenfolge. Sie werden zwischen die
        // Trainings einsortiert, damit Muscle Memory (×2) und Level genauso wirken wie bei Trainings.
        let activity = completions.filter { $0.completedAt <= now }.sorted { $0.completedAt < $1.completedAt }
        var nextActivity = 0
        var book = RecordBook()
        var lastDay: Date?
        var fullTrainingDays = Set<Date>()
        var weeks: [Date: WeekProgress] = [:]
        var goalPaid = Set<Date>()

        func weekStart(_ date: Date) -> Date {
            calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
        }

        func previousWeeks(before week: Date) -> [WeekProgress] {
            (1...QuestPool.lookbackWeeks).map { offset in
                calendar.date(byAdding: .weekOfYear, value: -offset, to: week).flatMap { weeks[$0] } ?? WeekProgress()
            }
        }

        // Alle gespeicherten Quests bis `limit` gutschreiben. Eine Pause, die in dieselbe Zeit fällt,
        // wird erst beim nächsten Training abgezogen (wie bisher), die Quest-XP kommen also davor.
        func creditActivity(until limit: Date) {
            while nextActivity < activity.count, activity[nextActivity].completedAt < limit {
                let completion = activity[nextActivity]
                nextActivity += 1
                var done = ledger.questsDone[completion.weekStart] ?? []
                guard !done.contains(completion.questID) else { continue }
                done.insert(completion.questID)
                ledger.questsDone[completion.weekStart] = done
                let best = ledger.bestLevel
                let multiplier = ledger.level < best ? XP.muscleMemoryFactor : 1
                ledger.totalXP += completion.xp * multiplier
                let after = ledger.level
                ledger.bestLevel = max(best, after)
                if after >= best {
                    ledger.comebackDropXP = nil
                    ledger.comebackStart = nil
                }
            }
        }

        // Ablauf pro Training, streng chronologisch:
        // 1. Pause seit dem letzten Training abziehen (`applyPause`), dabei kann das Level sinken.
        // 2. Muscle Memory: Liegt man unter der Bestmarke, zählt alles doppelt (`multiplier`).
        // 3. Sätze, volles Training (ab 3 Sätzen, max. eins pro Tag), Rekorde.
        // 4. Wochenstand fortschreiben, dann Wochenziel und Quests gutschreiben (jeweils einmal pro Woche).
        // 5. Summe × Multiplikator auf das Konto, Aufschlüsselung für den Abschluss merken.
        for workout in workouts {
            creditActivity(until: workout.startedAt)
            let day = calendar.startOfDay(for: workout.startedAt)
            if let lastDay {
                ledger.applyPause(from: lastDay, to: day, calendar: calendar, weeklyGoal: weeklyGoal, comebackStart: workout.startedAt)
            }

            let levelBefore = ledger.level
            let bestBefore = ledger.bestLevel
            let multiplier = levelBefore < bestBefore ? XP.muscleMemoryFactor : 1
            var lines: [XPLine] = []

            // Sätze
            let sets = workout.doneSetCount
            let countedSets = min(sets, XP.maxSetsPerWorkout)
            if countedSets > 0 {
                let title = sets > countedSets
                    ? L("\(sets) Sätze (max. \(countedSets) zählen)", "\(sets) sets (max. \(countedSets) count)")
                    : L("\(sets) Sätze", "\(sets) sets")
                lines.append(XPLine(id: "sets", title: title, xp: countedSets * XP.perSet))
            }

            // Volles Training: ab 3 Sätzen, höchstens eins pro Tag.
            if sets < XP.minSetsForWorkout {
                lines.append(XPLine(id: "workout", title: L("Training zählt ab \(XP.minSetsForWorkout) Sätzen", "Workout counts from \(XP.minSetsForWorkout) sets"), xp: 0))
            } else if fullTrainingDays.contains(day) {
                lines.append(XPLine(id: "workout", title: L("Zweites Training heute: nur Satz-XP", "Second workout today: set XP only"), xp: 0))
            } else {
                fullTrainingDays.insert(day)
                lines.append(XPLine(id: "workout", title: L("Training abgeschlossen", "Workout finished"), xp: XP.perWorkout))
            }

            // Rekorde
            var records = 0
            for item in workout.items {
                for set in item.doneSets {
                    if book.isRecord(name: item.name, set.side) {
                        records += 1
                    }
                    book.register(name: item.name, set.side)
                }
            }
            let paidRecords = min(records, XP.maxRecordsPerWorkout)
            if paidRecords > 0 {
                let title: String
                if records == 1 {
                    title = L("Rekord", "Record")
                } else if records > paidRecords {
                    title = L("\(records) Rekorde (max. \(paidRecords) zählen)", "\(records) records (max. \(paidRecords) count)")
                } else {
                    title = L("\(records) Rekorde", "\(records) records")
                }
                lines.append(XPLine(id: "records", title: title, xp: paidRecords * XP.perRecord))
            }

            // Woche: Wochenziel und Quests
            let week = weekStart(workout.startedAt)
            var progress = weeks[week] ?? WeekProgress()
            // Fürs Wochenziel zählen nur volle Trainings (ab 3 Sätzen, max. 1 pro Tag).
            if lines.contains(where: { $0.id == "workout" && $0.xp > 0 }) {
                progress.sessions += 1
                // Wochentag mit Montag = 0 (der Kalender beginnt am Montag).
                let weekday = (calendar.component(.weekday, from: day) - calendar.firstWeekday + 7) % 7
                if weekday <= QuestPool.earlyStartLastWeekday {
                    progress.earlyStart = true
                }
            }
            progress.records += records
            for item in workout.items {
                progress.muscleSets[item.muscle, default: 0] += item.doneSets.count
            }
            weeks[week] = progress

            if progress.sessions >= weeklyGoal && !goalPaid.contains(week) {
                goalPaid.insert(week)
                lines.append(XPLine(id: "goal", title: L("Wochenziel erreicht", "Weekly goal reached"), xp: XP.weeklyGoal))
            }

            var done = ledger.questsDone[week] ?? []
            let weekQuests = QuestPool.quests(previousWeeks: previousWeeks(before: week))
            for quest in weekQuests where !done.contains(quest.id) && quest.isDone(progress) {
                done.insert(quest.id)
                lines.append(XPLine(id: "quest-\(quest.id)", title: L("Quest: ", "Quest: ") + quest.title(), xp: quest.xp))
            }
            ledger.questsDone[week] = done

            // Gutschreiben
            let subtotal = lines.reduce(0) { $0 + $1.xp }
            ledger.totalXP += subtotal * multiplier
            let levelAfter = ledger.level
            ledger.entries[workout.id] = WorkoutXP(
                lines: lines,
                subtotal: subtotal,
                multiplier: multiplier,
                levelBefore: levelBefore,
                levelAfter: levelAfter,
                bestLevel: bestBefore
            )
            ledger.bestLevel = max(bestBefore, levelAfter)
            if levelAfter >= bestBefore {
                ledger.comebackDropXP = nil
                ledger.comebackStart = nil
            }
            lastDay = day
        }

        creditActivity(until: now.addingTimeInterval(1))

        // Laufende Pause bis heute: Das Level sinkt schon, bevor das nächste Training startet.
        if let lastDay {
            ledger.applyPause(from: lastDay, to: calendar.startOfDay(for: now), calendar: calendar, weeklyGoal: weeklyGoal, comebackStart: nil)
        }
        ledger.weekProgress = weeks
        return ledger
    }

    // `gap - 1` = Tage ohne Training zwischen den beiden Trainingstagen (Montag → Mittwoch = 1 freier Tag).
    private mutating func applyPause(from lastDay: Date, to day: Date, calendar: Calendar, weeklyGoal: Int, comebackStart: Date?) {
        let gap = calendar.dateComponents([.day], from: lastDay, to: day).day ?? 0
        let loss = Comeback.levelLoss(pauseDays: gap - 1)
        guard loss > 0 else { return }
        let before = level
        totalXP = Comeback.apply(loss: loss, to: totalXP, maxXPLoss: Comeback.maxXPLoss(weeklyGoal: weeklyGoal))
        if level < before {
            comebackDropXP = totalXP
            self.comebackStart = comebackStart
        }
    }
}

/// Berechnet alle Kennzahlen aus den abgeschlossenen Trainings.
struct ProgressEngine {
    let workouts: [Workout]
    let weeklyGoal: Int
    let now: Date
    let calendar: Calendar
    let ledger: XPLedger
    /// Dieselben Trainings als Kopie (gleiche Reihenfolge wie `workouts`). Alle Berechnungen laufen hierüber.
    let snapshots: [WorkoutSnapshot]
    /// Trainings nach Kalenderwoche, einmal vorsortiert. Vorher wurde für jede Wochenabfrage
    /// der ganze Verlauf durchsucht (Streak, Kraftkurve, Volumen), das wächst mit vielen Trainings.
    private let byWeek: [Date: [WorkoutSnapshot]]

    /// `snapshot` liefert die Kopie eines Trainings. Standard: jedes Mal frisch aus der Datenbank lesen.
    /// `ProgressCache` übergibt hier seinen Zwischenspeicher, dann wird nur gelesen, was neu ist.
    /// Kalender für alle Wochen-Berechnungen: Woche beginnt am Montag, ISO-Kalenderwochen.
    /// Auch `ActivityQuestTracker` nutzt ihn, damit gespeicherte Quests in derselben Woche landen.
    static func makeCalendar() -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        cal.minimumDaysInFirstWeek = 4
        cal.locale = Locale(identifier: "de_DE")
        return cal
    }

    init(workouts: [Workout], completions: [QuestCompletion] = [], weeklyGoal: Int, now: Date = .now,
         snapshot: (Workout) -> WorkoutSnapshot = WorkoutSnapshot.init) {
        #if DEBUG
        let measureStart = Date()
        #endif
        let finished = workouts
            .filter { $0.finishedAt != nil }
            .sorted { $0.startedAt < $1.startedAt }
        let goal = max(1, weeklyGoal)
        let cal = Self.makeCalendar()

        self.workouts = finished
        self.weeklyGoal = goal
        self.now = now
        self.calendar = cal
        #if DEBUG
        let readStart = Date()
        #endif
        let snapshots = finished.map(snapshot)
        #if DEBUG
        let readMs = Date().timeIntervalSince(readStart) * 1000
        #endif
        self.snapshots = snapshots
        self.ledger = XPLedger.build(workouts: snapshots, completions: completions, weeklyGoal: goal, calendar: cal, now: now)

        var groups: [Date: [WorkoutSnapshot]] = [:]
        for workout in snapshots {
            let start = cal.dateInterval(of: .weekOfYear, for: workout.startedAt)?.start ?? cal.startOfDay(for: workout.startedAt)
            groups[start, default: []].append(workout)
        }
        self.byWeek = groups

        #if DEBUG
        // Nur in Builds aus Xcode: meldet in der Konsole, wenn die Berechnung spürbar Zeit braucht.
        // Ein Bild hat bei 60 Hz etwa 16 ms. Bleibt die Konsole still, ist alles unter 4 ms.
        let ms = Date().timeIntervalSince(measureStart) * 1000
        if ms > 4 {
            print("⏱ ProgressEngine: \(finished.count) Trainings in \(String(format: "%.1f", ms)) ms (davon Daten lesen \(String(format: "%.1f", readMs)) ms)")
        }
        #endif
    }

    // MARK: Wochen

    func weekStart(_ date: Date) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
    }

    var currentWeekStart: Date { weekStart(now) }

    func sessions(inWeekOf start: Date) -> [WorkoutSnapshot] {
        byWeek[start] ?? []
    }

    var workoutsThisWeek: [WorkoutSnapshot] { sessions(inWeekOf: currentWeekStart) }

    /// Wochen von der Woche des ersten Trainings bis heute, inklusive beider. Für „Alle“ in der Statistik.
    var weeksSinceFirstWorkout: Int {
        guard let first = snapshots.first?.startedAt else { return 1 }
        let weeks = calendar.dateComponents([.weekOfYear], from: weekStart(first), to: currentWeekStart).weekOfYear ?? 0
        return max(weeks + 1, 1)
    }

    func weeksBack(_ count: Int) -> [Date] {
        (0..<count).reversed().compactMap {
            calendar.date(byAdding: .weekOfYear, value: -$0, to: currentWeekStart)
        }
    }

    /// Tage mit vollem Training (ab 3 Sätzen). Mehrere Trainings am selben Tag zählen einmal.
    func fullTrainingDays(inWeekOf start: Date) -> Set<Date> {
        Set(sessions(inWeekOf: start)
            .filter { $0.doneSetCount >= XP.minSetsForWorkout }
            .map { calendar.startOfDay(for: $0.startedAt) })
    }

    /// Volle Trainings einer Woche. Zählt für Wochenziel und Streak.
    func fullTrainings(inWeekOf start: Date) -> Int {
        fullTrainingDays(inWeekOf: start).count
    }

    var fullTrainingsThisWeek: Int { fullTrainings(inWeekOf: currentWeekStart) }

    func weeklyFullTrainings(weeks: Int) -> [WeekValue] {
        weeksBack(weeks).map { WeekValue(weekStart: $0, value: Double(fullTrainings(inWeekOf: $0))) }
    }

    /// Ø Trainings pro Woche in den letzten 4 abgeschlossenen Wochen.
    var averageWorkoutsPerWeek: Double {
        let pastWeeks = weeksBack(5).dropLast()
        return Double(pastWeeks.map { sessions(inWeekOf: $0).count }.reduce(0, +)) / Double(max(pastWeeks.count, 1))
    }

    /// Tage mit vollem Training im laufenden Monat.
    var trainingDaysThisMonth: Int {
        Set(snapshots
            .filter { $0.doneSetCount >= XP.minSetsForWorkout && calendar.isDate($0.startedAt, equalTo: now, toGranularity: .month) }
            .map { calendar.startOfDay(for: $0.startedAt) }).count
    }

    // MARK: Sätze

    func doneSets(inWeekOf start: Date) -> Int {
        sessions(inWeekOf: start).reduce(0) { $0 + $1.doneSetCount }
    }

    func weeklyDoneSets(weeks: Int) -> [WeekValue] {
        weeksBack(weeks).map { WeekValue(weekStart: $0, value: Double(doneSets(inWeekOf: $0))) }
    }

    var doneSetsThisWeek: Int { doneSets(inWeekOf: currentWeekStart) }

    /// Wochentage (0 = Montag) mit vollem Training in dieser Woche.
    var trainedWeekdaysThisWeek: Set<Int> {
        Set(fullTrainingDays(inWeekOf: currentWeekStart).map { weekdayIndex($0) })
    }

    func weekdayIndex(_ date: Date) -> Int {
        (calendar.component(.weekday, from: date) + 5) % 7
    }

    var todayIndex: Int { weekdayIndex(now) }

    // MARK: Volumen

    func volume(inWeekOf start: Date) -> Double {
        sessions(inWeekOf: start).reduce(0) { $0 + $1.volume }
    }

    func weeklyVolumes(weeks: Int = 8) -> [WeekValue] {
        weeksBack(weeks).map { WeekValue(weekStart: $0, value: volume(inWeekOf: $0)) }
    }

    var volumeThisWeek: Double { volume(inWeekOf: currentWeekStart) }

    /// Veränderung der Vorwoche gegenüber der Woche davor.
    var volumeTrend: Double? {
        let weeks = weeksBack(3)
        let last = volume(inWeekOf: weeks[1])
        let before = volume(inWeekOf: weeks[0])
        guard before > 0 else { return nil }
        return last / before - 1
    }

    // MARK: Streak

    func goalReached(inWeekOf start: Date) -> Bool {
        fullTrainings(inWeekOf: start) >= weeklyGoal
    }

    // Geht von der aktuellen Woche rückwärts, bis eine Woche ohne erreichtes Ziel kommt.
    // Für Abzeichen zählt `longestStreakWeeks`, damit eine Pause nichts wieder wegnimmt.
    /// Wochen in Folge mit erreichtem Ziel. Die laufende Woche bricht die Serie nicht.
    var streakWeeks: Int {
        var streak = goalReached(inWeekOf: currentWeekStart) ? 1 : 0
        var week = currentWeekStart
        while true {
            guard let previous = calendar.date(byAdding: .weekOfYear, value: -1, to: week) else { break }
            if goalReached(inWeekOf: previous) {
                streak += 1
                week = previous
            } else {
                break
            }
        }
        return streak
    }

    /// Längste Serie, die je erreicht wurde (Q2 aus dem Code-Review). Für Abzeichen: Einmal verdient,
    /// bleibt ein Abzeichen auch nach einer Pause freigeschaltet („Pausen verzeihen“).
    var longestStreakWeeks: Int {
        let reachedWeeks = byWeek.keys.filter { goalReached(inWeekOf: $0) }.sorted()
        var best = 0
        var run = 0
        var previousWeek: Date?
        for week in reachedWeeks {
            if let last = previousWeek, calendar.date(byAdding: .weekOfYear, value: 1, to: last) == week {
                run += 1
            } else {
                run = 1
            }
            best = max(best, run)
            previousWeek = week
        }
        return max(best, streakWeeks)
    }

    // MARK: Rekorde

    /// Alle Rekord-Sätze mit Datum (chronologisch berechnet).
    var recordDates: [(name: String, date: Date)] {
        recordSets.map { ($0.name, $0.date) }
    }

    /// Wie `recordDates`, mit den Werten des Satzes (für den Crew-Feed).
    var recordSets: [(name: String, date: Date, side: SetSides)] {
        var book = RecordBook()
        var result: [(name: String, date: Date, side: SetSides)] = []
        for workout in snapshots {
            for item in workout.items {
                for set in item.doneSets {
                    if book.isRecord(name: item.name, set.side) {
                        result.append((item.name, set.completedAt ?? workout.startedAt, set.side))
                    }
                    book.register(name: item.name, set.side)
                }
            }
        }
        return result
    }

    /// Aus dem XP-Ledger, damit nicht der ganze Verlauf ein zweites Mal durchgerechnet wird.
    var recordsThisWeek: Int {
        ledger.weekProgress[currentWeekStart]?.records ?? 0
    }

    var recordsThisMonth: Int {
        recordDates.filter { calendar.isDate($0.date, equalTo: now, toGranularity: .month) }.count
    }

    // MARK: XP & Level

    /// Aktuelle XP, nach einem möglichen Pausen-Abzug.
    var totalXP: Int { ledger.totalXP }

    var level: (level: Int, into: Int, needed: Int) { XP.level(for: totalXP) }

    /// Höchstes Level, das je erreicht wurde (goldener Schatten im Comeback).
    var bestLevel: Int { ledger.bestLevel }

    /// XP-Aufschlüsselung eines abgeschlossenen Trainings.
    func xp(for workout: Workout) -> WorkoutXP? {
        ledger.entries[ObjectIdentifier(workout)]
    }

    // MARK: Comeback

    /// Gesetzt, solange man nach einer Pause unter der eigenen Bestmarke liegt.
    var comeback: ComebackStatus? {
        let current = level.level
        guard current < ledger.bestLevel, let dropXP = ledger.comebackDropXP else { return nil }
        let goalXP = XP.threshold(ofLevel: ledger.bestLevel)
        let span = max(goalXP - dropXP, 1)
        let progress = min(max(Double(totalXP - dropXP) / Double(span), 0), 1)
        let done = ledger.comebackStart.map { start in
            Set(snapshots
                .filter { $0.startedAt >= start && $0.doneSetCount >= XP.minSetsForWorkout }
                .map { calendar.startOfDay(for: $0.startedAt) }).count
        } ?? 0
        let perTraining = max(estimatedXPPerTraining * XP.muscleMemoryFactor, 1)
        let left = max(1, Int((Double(max(goalXP - totalXP, 0)) / Double(perTraining)).rounded(.up)))
        return ComebackStatus(
            level: current,
            bestLevel: ledger.bestLevel,
            progress: progress,
            startedAt: ledger.comebackStart,
            trainingsDone: done,
            trainingsLeft: left
        )
    }

    /// Grobe XP pro Training ohne Muscle Memory: Training + übliche Satzzahl + Anteil am Wochenziel.
    /// Quests und Rekorde bleiben außen vor, damit die Schätzung eher vorsichtig ist.
    private var estimatedXPPerTraining: Int {
        let recent = snapshots.suffix(10)
        let avgSets = recent.isEmpty ? 15 : recent.reduce(0) { $0 + $1.doneSetCount } / recent.count
        return XP.perWorkout + min(avgSets, XP.maxSetsPerWorkout) * XP.perSet + XP.weeklyGoal / weeklyGoal
    }

    // MARK: Quests

    /// Trainings-Quests dieser Woche (heute nur „Früher Start“). Cardio und Schritte zeigt das Dashboard
    /// über `ActivityQuestTracker`, erledigt sind sie, wenn sie in `questsDone` stehen.
    var quests: [Quest] {
        let done = ledger.questsDone[currentWeekStart] ?? []
        let week = ledger.weekProgress[currentWeekStart] ?? WeekProgress()
        let previous = (1...QuestPool.lookbackWeeks).map { offset in
            calendar.date(byAdding: .weekOfYear, value: -offset, to: currentWeekStart)
                .flatMap { ledger.weekProgress[$0] } ?? WeekProgress()
        }
        return QuestPool.quests(previousWeeks: previous).map {
            let p = $0.progress(week)
            let isDone = done.contains($0.id)
            var quest = Quest(id: $0.id, title: $0.title(), xp: $0.xp, done: isDone, progress: p.current, target: p.target)
            if $0.id == QuestPool.earlyStart.id && !isDone {
                quest.expired = todayIndex > QuestPool.earlyStartLastWeekday
            }
            return quest
        }
    }

    /// Ist eine gespeicherte Quest (Cardio, Schritte) in dieser Woche erledigt?
    func isActivityQuestDone(_ quest: ActivityQuest) -> Bool {
        ledger.questsDone[currentWeekStart]?.contains(quest.rawValue) ?? false
    }

    // MARK: Muskeln

    /// Arbeitssätze pro Muskel in dieser Woche. Aufwärmsätze (unter der Hälfte des Top-Gewichts) zählen seit
    /// 02.11.2026 nicht mehr, gleiche Zählung wie „Volumen und Kraft“ (`VolumeStrength.workingSets`).
    var muscleSetsThisWeek: [String: Int] {
        muscleSets(inWeekOf: currentWeekStart)
    }

    func muscleSets(inWeekOf start: Date) -> [String: Int] {
        var result: [String: Int] = [:]
        for workout in sessions(inWeekOf: start) {
            for item in workout.items {
                result[item.muscle, default: 0] += VolumeStrength.workingSets(item)
            }
        }
        return result
    }

    // MARK: Kraftkurve

    /// Bestes geschätztes Maximum pro Woche für eine Übung.
    func e1RMSeries(exercise: String, weeks: Int) -> [WeekValue] {
        weeksBack(weeks).compactMap { start in
            let best = sessions(inWeekOf: start)
                .flatMap { $0.items.filter { $0.name == exercise } }
                .flatMap { $0.doneSets }
                .map(\.e1RM)
                .max()
            guard let best, best > 0 else { return nil }
            return WeekValue(weekStart: start, value: (best * 10).rounded() / 10)
        }
    }

    /// Übungen sortiert nach Häufigkeit (nur mit Gewicht).
    var trackedExercises: [String] {
        Self.measure("Übungsliste") { () -> [String] in
            var counts: [String: Int] = [:]
            for workout in snapshots {
                for item in workout.items where item.doneSets.contains(where: { $0.weight > 0 }) {
                    counts[item.name, default: 0] += 1
                }
            }
            return counts.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }.map(\.key)
        }
    }

    /// Übung, deren Kraftkurve seit mindestens 3 Wochen nicht mehr steigt.
    var plateau: Plateau? {
        Self.measure("Plateau") { () -> Plateau? in
            for name in trackedExercises {
                let series = e1RMSeries(exercise: name, weeks: 5)
                guard series.count >= 4 else { continue }
                let recent = series.suffix(3).map(\.value)
                let reference = series[series.count - 4].value
                if let top = recent.max(), top <= reference + 0.5 {
                    return Plateau(exercise: name, weeks: 3, value: reference)
                }
            }
            return nil
        }
    }

    // MARK: Kalender

    /// Trainingsintensität pro Tag (0 = kein Training, 1–3 = Volumen-Stufe).
    func dayLevels(weeks: Int) -> [[Int]] {
        Self.measure("Kalender") { () -> [[Int]] in
            let starts = weeksBack(weeks)
            // Volumen einmal pro Tag sammeln. Vorher wurde für jeden der 84 Kalendertage
            // der ganze Verlauf durchsucht und das Volumen jedes Trainings mehrfach berechnet.
            var volumeByDay: [Date: Double] = [:]
            var allVolumes: [Double] = []
            for workout in snapshots {
                let volume = workout.volume
                if volume > 0 { allVolumes.append(volume) }
                volumeByDay[calendar.startOfDay(for: workout.startedAt), default: 0] += volume
            }
            allVolumes.sort()
            let low = allVolumes.isEmpty ? 0 : allVolumes[allVolumes.count / 3]
            let high = allVolumes.isEmpty ? 0 : allVolumes[(allVolumes.count * 2) / 3]
            return starts.map { start in
                (0..<7).map { day in
                    guard let date = calendar.date(byAdding: .day, value: day, to: start),
                          let volume = volumeByDay[calendar.startOfDay(for: date)] else { return 0 }
                    if volume >= high { return 3 }
                    if volume >= low { return 2 }
                    return 1
                }
            }
        }
    }

    /// Nur in Builds aus Xcode: meldet in der Konsole, wenn ein Teil der Statistik länger als 4 ms braucht.
    static func measure<T>(_ label: String, _ work: () -> T) -> T {
        #if DEBUG
        let start = Date()
        let result = work()
        let ms = Date().timeIntervalSince(start) * 1000
        if ms > 4 {
            print("⏱ \(label): \(String(format: "%.1f", ms)) ms")
        }
        return result
        #else
        return work()
        #endif
    }

    var totalVolume: Double { snapshots.reduce(0) { $0 + $1.volume } }
}

/// Setzt die Rekord-Markierung aller Sätze neu, z. B. nachdem ein vergangenes Training bearbeitet wurde.
// Dieselbe chronologische Rekord-Suche gibt es auch in `XPLedger.build` und `recordDates`.
// Hier werden die Markierungen `isRecord` in der Datenbank gesetzt, dort nur gezählt.
enum RecordRecalculator {
    static func recompute(_ workouts: [Workout]) {
        var book = RecordBook()
        let finished = workouts
            .filter { $0.finishedAt != nil }
            .sorted { $0.startedAt < $1.startedAt }
        for workout in finished {
            for item in workout.orderedItems {
                for set in item.orderedSets where set.done {
                    let record = book.isRecord(name: item.name, set.side)
                    if set.isRecord != record {
                        set.isRecord = record
                    }
                    book.register(name: item.name, set.side)
                }
            }
        }
    }
}
