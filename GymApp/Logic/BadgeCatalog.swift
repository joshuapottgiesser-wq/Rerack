//
//  BadgeCatalog.swift
//
//  Alle Abzeichen nach „Runde 2“ (Joshi, 29.10.2026): Familien mit Stufen, Material pro Stufe, Fortschritt
//  für gesperrte Abzeichen. „Erfolge“ und der Moment nach dem Strong-Import nutzen dieselbe Liste.
//  Alles wird bei jedem Öffnen aus dem Verlauf berechnet; dauerhaft speichern kommt mit `SchemaV3`.
//  Der Strong-Import zählt mit (Joshi: Wechsler belohnen), Rekorde dabei wie bei den XP max. 2 pro Training.
//  Ausnahme Rerack-eigene Abzeichen (Joshi, 29.10.2026): Früher Vogel, Jahresringe, Jahrestag und Gleichgewicht
//  zählen nur Trainings in Rerack. Trainings, Serie, Gewicht, Rekorde und Comeback zählen den Import mit.
//  Schwellen außer dem Kilo-Club sind Vorschläge (Stand `docs/ENTSCHEIDUNGEN.md` und Obsidian `badges.md`).
//

import Foundation

/// Material eines Abzeichens. Bei Stufen-Abzeichen entspricht es der Stufe.
enum BadgeMaterial: Equatable {
    case bronze, silver, gold, glut, legend, teal, ice

    var label: String {
        switch self {
        case .bronze: return "Bronze"
        case .silver: return L("Silber", "Silver")
        case .gold: return "Gold"
        case .glut: return L("Glut", "Ember")
        case .legend: return L("Legendär", "Legendary")
        case .teal: return L("Einzel", "Single")
        case .ice: return "Event"
        }
    }
}

/// Was auf dem Abzeichen abgebildet ist.
enum BadgeMotif: Equatable {
    /// Hantelstange: Scheiben pro Seite, Biegung der Stange in Grad.
    case barbell(plates: Int, bend: Double)
    /// Strichliste mit so vielen Fünferblöcken.
    case tally(groups: Int)
    /// Flamme, wächst mit der Stufe (Faktor).
    case flame(scale: Double)
    case risingPlate, crown, phoenix
    /// Baumquerschnitt mit so vielen Jahren.
    case treeRings(years: Int)
    /// Berg, Höhe des Gipfels in Grafik-Einheiten.
    case mountain(height: Double)
    case bolt, track, flag, footprint, sunrise, balance, mystery, snow
}

/// Ein Abzeichen mit seinem aktuellen Zustand.
struct AwardBadge: Identifiable, Equatable {
    let id: String
    let title: String
    let detail: String
    let material: BadgeMaterial
    let motif: BadgeMotif
    /// Text auf dem Abzeichen selbst (z. B. „200 KG“), leer = keiner.
    let label: String
    let unlocked: Bool
    /// Fortschritt bis zum Freischalten (0…1), freigeschaltet = 1.
    let progress: Double
    /// Z. B. „62 / 150“. Leer, wenn es nichts zu zählen gibt.
    let progressText: String
    /// Versteckt: Name und Bedingung erst nach dem Freischalten sichtbar.
    var hidden = false
    /// Event-Abzeichen, das es erst mit Events gibt.
    var isEvent = false

    var materialLabel: String {
        if hidden { return L("Versteckt", "Hidden") }
        if isEvent { return L("Event · später", "Event · later") }
        return material.label
    }
}

struct BadgeFamily: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let badges: [AwardBadge]
}

/// Auf dem Haupt-Thread, weil „Angekommen“ `StarterStep` und Cardio `ActivityStore` liest (beide `@MainActor`).
/// Aufgerufen wird es nur aus Ansichten und dem Import-Task, die dort ohnehin laufen.
@MainActor
enum BadgeCatalog {
    /// Abzeichen, das an der Einführung hängt, nicht an Trainings.
    static let introBadgeID = "arrived"

    static func badges(engine: ProgressEngine) -> [AwardBadge] {
        families(engine: engine).flatMap(\.badges)
    }

    /// Abzeichen, die durch Trainings freigeschaltet sind (ohne das Einführungs-Abzeichen).
    static func trainingUnlockedIDs(engine: ProgressEngine) -> Set<String> {
        Set(badges(engine: engine).filter { $0.unlocked && $0.id != introBadgeID }.map(\.id))
    }

    /// Abzeichen, die zwischen `before` und `after` freigeschaltet wurden und noch nie gezeigt wurden
    /// (`BadgeSeen`), in Katalog-Reihenfolge. Für das Pop-up im Abschluss (Joshi, 04.11.2026). Der Vergleich
    /// verhindert, dass nach einem Update alte, nie angesehene Abzeichen auf einmal aufploppen; die schmiedet
    /// weiter „Erfolge“. Ohne „Angekommen“, das gehört zur Einführung.
    static func newlyUnlocked(before: ProgressEngine, after: ProgressEngine) -> [AwardBadge] {
        let had = trainingUnlockedIDs(engine: before)
        let seen = BadgeSeen.ids
        return badges(engine: after).filter {
            $0.unlocked && $0.id != introBadgeID && !had.contains($0.id) && !seen.contains($0.id)
        }
    }

    /// Letztes Ergebnis. „Erfolge“ zeichnet sich beim Schmieden für jedes Abzeichen neu, ohne Merker würde
    /// jedes Mal der ganze Verlauf durchgerechnet.
    private static var memo: (key: MemoKey, families: [BadgeFamily])?

    private struct MemoKey: Equatable {
        let workouts: Int
        let totalXP: Int
        let volume: Double
        let cacheVersion: Int
        let activityVersion: Int
        let arrived: Bool
        let language: String
        let day: Date
    }

    static func families(engine: ProgressEngine) -> [BadgeFamily] {
        let key = MemoKey(
            workouts: engine.snapshots.count,
            totalXP: engine.ledger.totalXP,
            volume: engine.totalVolume,
            cacheVersion: ProgressCache.shared.version,
            activityVersion: ActivityStore.shared.version,
            arrived: StarterStep.arrivedBadgeUnlocked,
            language: UserDefaults.standard.string(forKey: AppLanguage.storageKey) ?? "",
            day: engine.calendar.startOfDay(for: engine.now)
        )
        if let cached = memo, cached.key == key { return cached.families }
        let result = computeFamilies(engine: engine)
        memo = (key, result)
        return result
    }

    private static func computeFamilies(engine: ProgressEngine) -> [BadgeFamily] {
        let m = BadgeMetrics(engine: engine, cardio: ActivityStore.shared.cardio)
        let materials: [BadgeMaterial] = [.bronze, .silver, .gold, .glut, .legend]
        let fourTiers: [BadgeMaterial] = [.bronze, .silver, .gold, .legend]

        /// Stufen-Abzeichen: freigeschaltet ab `goal`, Fortschritt `value / goal`.
        func tier(_ id: String, _ title: String, _ detail: String, _ material: BadgeMaterial, _ motif: BadgeMotif,
                  label: String, value: Double, goal: Double, unit: String = "") -> AwardBadge {
            let unlocked = value >= goal
            let shown = Fmt.int(Int(min(value, goal).rounded(.down)))
            let text = unlocked ? "" : "\(shown) / \(Fmt.int(Int(goal)))\(unit)"
            return AwardBadge(id: id, title: title, detail: detail, material: material, motif: motif, label: label,
                              unlocked: unlocked, progress: min(max(value / goal, 0), 1), progressText: text)
        }

        /// Einzel-Abzeichen ohne Zähler oder mit einfachem Zähler.
        func single(_ id: String, _ title: String, _ detail: String, _ material: BadgeMaterial, _ motif: BadgeMotif,
                    label: String = "", unlocked: Bool, progress: Double = 0, text: String = "") -> AwardBadge {
            AwardBadge(id: id, title: title, detail: detail, material: material, motif: motif, label: label,
                       unlocked: unlocked, progress: unlocked ? 1 : min(max(progress, 0), 1), progressText: unlocked ? "" : text)
        }

        let kiloGoals = BadgeMetrics.kiloGoals
        let kiloBend: [Double] = [0, 0, 1, 3, 7]
        let kilo = kiloGoals.enumerated().map { index, goal in
            tier("kilo\(Int(goal))", L("\(Int(goal)) kg Club", "\(Int(goal)) kg club"),
                 index == 4 ? L("Gesamt \(Int(goal)) kg · Elite", "\(Int(goal)) kg total · elite") : L("Gesamt \(Int(goal)) kg", "\(Int(goal)) kg total"),
                 materials[index], .barbell(plates: index + 1, bend: kiloBend[index]),
                 label: "\(Int(goal)) KG", value: m.kiloTotal, goal: goal, unit: " kg")
        }

        let trainingGoals: [(Int, String, String)] = [
            (25, "Dranbleiber", "Regular"), (75, "Eiserner Wille", "Iron will"), (150, "Stammgast", "Regular guest"),
            (300, "Inventar", "Part of the furniture"), (500, "Fundament", "Foundation")
        ]
        let tallyGroups = [1, 2, 3, 4, 6]
        let trainings = trainingGoals.enumerated().map { index, entry in
            tier("train\(entry.0)", L(entry.1, entry.2), L("\(entry.0) Trainings", "\(entry.0) workouts"),
                 materials[index], .tally(groups: tallyGroups[index]),
                 label: "\(entry.0)", value: Double(m.fullTrainings), goal: Double(entry.0))
        }

        let streakGoals: [(Int, String, String)] = [(8, "Funke", "Spark"), (16, "Feuer", "Fire"), (26, "Esse", "Forge"), (52, "Ewige Flamme", "Eternal flame")]
        let flameScale = [0.55, 0.72, 0.88, 1.05]
        let streak = streakGoals.enumerated().map { index, entry in
            tier("streak\(entry.0)", L(entry.1, entry.2), L("\(entry.0) Wochen Serie", "\(entry.0)-week streak"),
                 fourTiers[index], .flame(scale: flameScale[index]),
                 label: L("\(entry.0) WOCHEN", "\(entry.0) WEEKS"), value: Double(m.longestStreak), goal: Double(entry.0))
        }

        let comeback = [
            single("comeback", L("Zurück im Rack", "Back in the rack"),
                   L("Nach 4+ Wochen Pause 6 Trainings in 3 Wochen", "After a 4+ week break, 6 workouts in 3 weeks"),
                   .glut, .risingPlate, unlocked: m.comebackBest >= 6,
                   progress: Double(m.comebackBest) / 6, text: m.hadLongBreak ? "\(m.comebackBest) / 6" : ""),
            single("regained", L("Zurückerobert", "Reclaimed"),
                   L("Alte Bestmarke nach einer Pause wieder erreicht", "Old best level reached again after a break"),
                   .gold, .crown, label: L("BESTMARKE", "BEST"), unlocked: m.regained),
            single("phoenix", L("Phönix", "Phoenix"),
                   L("Nach 8+ Wochen Pause die Bestmarke übertroffen", "Beat your best level after an 8+ week break"),
                   .legend, .phoenix, unlocked: m.phoenix)
        ]

        let yearGoals = [1, 2, 3, 5]
        let yearTitles = [("Erster Ring", "First ring"), ("Zwei Ringe", "Two rings"), ("Drei Ringe", "Three rings"), ("Alter Baum", "Old tree")]
        let years = yearGoals.enumerated().map { index, goal in
            tier("years\(goal)", L(yearTitles[index].0, yearTitles[index].1),
                 goal == 1 ? L("1 starkes Jahr (40+ Trainingswochen)", "1 strong year (40+ training weeks)") : L("\(goal) starke Jahre", "\(goal) strong years"),
                 fourTiers[index], .treeRings(years: goal),
                 label: goal == 1 ? L("1 JAHR", "1 YEAR") : L("\(goal) JAHRE", "\(goal) YEARS"),
                 value: Double(m.strongYears), goal: Double(goal))
        }

        let volumeGoals: [(Double, String, String)] = [(50, "Hügel", "Hill"), (250, "Gipfelstürmer", "Summiteer"), (1_000, "Schwertransport", "Heavy haul"),
                                                      (2_500, "Vulkan", "Volcano"), (5_000, "Bergversetzer", "Mountain mover")]
        let peaks: [Double] = [18, 30, 42, 52, 60]
        let volume = volumeGoals.enumerated().map { index, entry in
            tier("volume\(Int(entry.0))", L(entry.1, entry.2), L("\(Fmt.int(Int(entry.0))) t gesamt", "\(Fmt.int(Int(entry.0))) t total"),
                 materials[index], .mountain(height: peaks[index]),
                 label: "\(Fmt.int(Int(entry.0))) t", value: m.volumeTons, goal: entry.0, unit: " t")
        }

        let recordGoals: [(Int, String, String)] = [(10, "Durchbruch", "Breakthrough"), (50, "Rekordsammler", "Record collector"),
                                                    (150, "Rekordmaschine", "Record machine"), (300, "Blitzschlag", "Lightning strike")]
        let records = recordGoals.enumerated().map { index, entry in
            tier("records\(entry.0)", L(entry.1, entry.2), L("\(entry.0) Rekorde", "\(entry.0) records"),
                 fourTiers[index], .bolt, label: "\(entry.0)", value: Double(m.cappedRecords), goal: Double(entry.0))
        }

        let cardioGoals: [(Int, String, String)] = [(10, "Puls an", "Pulse on"), (50, "Langer Atem", "Staying power"),
                                                    (150, "Ausdauerwunder", "Endurance wonder"), (300, "Marathonherz", "Marathon heart")]
        let cardio = cardioGoals.enumerated().map { index, entry in
            tier("cardio\(entry.0)", L(entry.1, entry.2), L("\(entry.0) Std. Cardio", "\(entry.0) h cardio"),
                 fourTiers[index], .track, label: "\(entry.0) h", value: m.cardioHours, goal: Double(entry.0), unit: " h")
        }

        let special: [AwardBadge] = [
            single(introBadgeID, L("Angekommen", "Arrived"), L("Einführung abgeschlossen", "Intro finished"),
                   .teal, .flag, unlocked: StarterStep.arrivedBadgeUnlocked),
            single("first", L("Erster Schritt", "First step"), L("Erstes volles Training", "First full workout"),
                   .teal, .footprint, unlocked: m.fullTrainings >= 1),
            single("earlybird", L("Früher Vogel", "Early bird"), L("25 Wochen mit Training Mo–Mi in Rerack", "25 weeks training Mon–Wed in Rerack"),
                   .gold, .sunrise, label: L("25× MO–MI", "25× MON–WED"), unlocked: m.earlyWeeks >= 25,
                   progress: Double(m.earlyWeeks) / 25, text: "\(m.earlyWeeks) / 25"),
            single("balance", L("Gleichgewicht", "Balance"),
                   L("Bei 3 Übungen holt die schwächere Seite die stärkere ein", "In 3 exercises the weaker side catches up"),
                   .teal, .balance, unlocked: m.balancedExercises >= 3,
                   progress: Double(m.balancedExercises) / 3, text: "\(m.balancedExercises) / 3"),
            { () -> AwardBadge in
                var badge = single("anniversary", m.anniversary ? L("Jahrestag", "Anniversary") : "???",
                                   m.anniversary ? L("Training am Jahrestag deines ersten Trainings in Rerack", "Workout on the anniversary of your first Rerack workout")
                                                 : L("Verstecktes Abzeichen", "Hidden badge"),
                                   .legend, .mystery, unlocked: m.anniversary)
                badge.hidden = true
                return badge
            }(),
            { () -> AwardBadge in
                var badge = single("winterarc", "Winter Arc", L("Event-Challenge geschafft", "Event challenge completed"),
                                   .ice, .snow, unlocked: false)
                badge.isEvent = true
                return badge
            }()
        ]

        return [
            BadgeFamily(id: "kilo", title: L("Kilo-Club", "Kilo club"),
                        subtitle: L("Geschätzte Maxima aus Kniebeuge, Bankdrücken und Kreuzheben zusammen.", "Estimated maxes of squat, bench press and deadlift combined."),
                        badges: kilo),
            BadgeFamily(id: "trainings", title: L("Strichliste", "Tally"),
                        subtitle: L("Volle Trainings ab 3 Sätzen. Erscheinen zählt mehr als Stärke.", "Full workouts from 3 sets. Showing up counts more than strength."),
                        badges: trainings),
            BadgeFamily(id: "streak", title: L("Ewige Flamme", "Eternal flame"),
                        subtitle: L("Wochen in Folge mit Wochenziel. Zählt die längste Serie.", "Weeks in a row with your goal. Your longest streak counts."),
                        badges: streak),
            BadgeFamily(id: "comeback", title: "Comeback",
                        subtitle: L("Zurückkommen wird gefeiert, nicht bestraft.", "Coming back is celebrated, not punished."),
                        badges: comeback),
            BadgeFamily(id: "years", title: L("Jahresringe", "Tree rings"),
                        subtitle: L("Ein Ring für jedes Jahr in Rerack mit mindestens 40 Trainingswochen. Importierte Trainings zählen hier nicht.", "One ring for every year in Rerack with at least 40 training weeks. Imported workouts don't count here."),
                        badges: years),
            BadgeFamily(id: "volume", title: L("Bewegtes Gewicht", "Weight moved"),
                        subtitle: L("Gesamtvolumen aller Sätze.", "Total volume of all sets."),
                        badges: volume),
            BadgeFamily(id: "records", title: L("Rekorde", "Records"),
                        subtitle: L("Neue Bestwerte, max. 2 pro Training wie bei den XP.", "New bests, max. 2 per workout like XP."),
                        badges: records),
            BadgeFamily(id: "cardio", title: L("Laufbahn", "Track"),
                        subtitle: L("Gesamtzeit Cardio aus deinen Einträgen und dem Timer.", "Total cardio time from your entries and the timer."),
                        badges: cardio),
            BadgeFamily(id: "special", title: L("Besondere", "Special"),
                        subtitle: L("Einzelne Abzeichen ohne Stufen. Früher Vogel und das versteckte zählen nur Trainings in Rerack.", "Single badges without tiers. Early bird and the hidden one only count workouts in Rerack."),
                        badges: special)
        ]
    }
}

/// Alle Zahlen, die die Abzeichen brauchen, in einem Durchlauf über die Kopien der Trainings.
struct BadgeMetrics {
    var fullTrainings = 0
    var longestStreak = 0
    var volumeTons = 0.0
    var cappedRecords = 0
    var kiloTotal = 0.0
    var cardioHours = 0.0
    var earlyWeeks = 0
    var strongYears = 0
    /// Bestes Comeback: meiste volle Trainings in 3 Wochen nach einer Pause von 4+ Wochen.
    var comebackBest = 0
    var hadLongBreak = false
    var regained = false
    var phoenix = false
    var balancedExercises = 0
    var anniversary = false

    /// Übungen für den Kilo-Club (gespeicherte deutsche Namen, auch für den Strong-Import gemappt).
    static let kiloLifts = ["Kniebeuge", "Bankdrücken", "Kreuzheben"]
    /// Epley überschätzt bei vielen Wiederholungen stark, deshalb zählen für den Kilo-Club nur Sätze bis 10 Wdh.
    static let kiloMaxReps = 10
    /// Stufen des Kilo-Clubs in kg (Abzeichen und Karte auf dem Heute-Screen).
    static let kiloGoals: [Double] = [200, 300, 400, 500, 750]

    init(engine: ProgressEngine, cardio: [CardioEntry]) {
        let calendar = engine.calendar
        let snapshots = engine.snapshots
        longestStreak = engine.longestStreakWeeks
        volumeTons = engine.totalVolume / 1000
        cardioHours = Double(cardio.reduce(0) { $0 + $1.minutes }) / 60

        // Volle Trainings: ab 3 Sätzen, höchstens eins pro Tag (wie XP und Wochenziel).
        let fullDays = snapshots.filter { $0.doneSetCount >= XP.minSetsForWorkout }.map { calendar.startOfDay(for: $0.startedAt) }
        let uniqueDays = Array(Set(fullDays)).sorted()
        fullTrainings = uniqueDays.count

        // Nur Trainings in Rerack, ohne Strong-Import: für Früher Vogel, Jahresringe und Jahrestag.
        let rerackDays = Array(Set(snapshots
            .filter { !$0.fromStrong && $0.doneSetCount >= XP.minSetsForWorkout }
            .map { calendar.startOfDay(for: $0.startedAt) })).sorted()

        // Früher Vogel: Wochen mit einem vollen Rerack-Training von Montag bis Mittwoch.
        earlyWeeks = Set(rerackDays.filter { day in
            let weekday = (calendar.component(.weekday, from: day) - calendar.firstWeekday + 7) % 7
            return weekday <= QuestPool.earlyStartLastWeekday
        }.map { engine.weekStart($0) }).count

        // Rekorde (max. 2 pro Training), Kilo-Club und Gleichgewicht in einem Durchlauf.
        var book = RecordBook()
        var bestE1RM: [String: Double] = [:]
        var sawImbalance = Set<String>()
        var balanced = Set<String>()
        for workout in snapshots {
            var records = 0
            for item in workout.items {
                for set in item.doneSets {
                    if book.isRecord(name: item.name, set.side) { records += 1 }
                    book.register(name: item.name, set.side)
                    if Self.kiloLifts.contains(item.name), (1...Self.kiloMaxReps).contains(set.side.standard.reps) {
                        bestE1RM[item.name] = max(bestE1RM[item.name] ?? 0, set.e1RM)
                    }
                    // Gleichgewicht: Bei getrennten Seiten gab es erst einen Unterschied, später gleich viele Wdh.
                    if set.side.isSplit && !workout.fromStrong {
                        if set.side.repDifference > 0 {
                            sawImbalance.insert(item.name)
                        } else if sawImbalance.contains(item.name) {
                            balanced.insert(item.name)
                        }
                    }
                }
            }
            cappedRecords += min(records, XP.maxRecordsPerWorkout)
        }
        kiloTotal = Self.kiloLifts.reduce(0) { $0 + (bestE1RM[$1] ?? 0) }
        balancedExercises = balanced.count

        // Comeback: Pause von mind. 28 Tagen, danach volle Trainings in den ersten 21 Tagen zählen.
        for (index, day) in uniqueDays.enumerated() where index > 0 {
            let gap = calendar.dateComponents([.day], from: uniqueDays[index - 1], to: day).day ?? 0
            guard gap >= 28 else { continue }
            hadLongBreak = true
            let end = calendar.date(byAdding: .day, value: 21, to: day) ?? day
            let count = uniqueDays[index...].prefix(while: { $0 < end }).count
            comebackBest = max(comebackBest, count)
        }
        if let last = uniqueDays.last, (calendar.dateComponents([.day], from: last, to: engine.now).day ?? 0) >= 28 {
            hadLongBreak = true
        }

        // Zurückerobert / Phönix aus dem XP-Konto: Level vor und nach jedem Training.
        var lastDay: Date?
        var phoenixTarget: Int?
        for workout in snapshots {
            let day = calendar.startOfDay(for: workout.startedAt)
            guard let entry = engine.ledger.entries[workout.id] else { continue }
            if let lastDay, (calendar.dateComponents([.day], from: lastDay, to: day).day ?? 0) >= 56 {
                phoenixTarget = entry.bestLevel
            }
            if entry.levelBefore < entry.bestLevel && entry.levelAfter >= entry.bestLevel {
                regained = true
            }
            if let target = phoenixTarget, entry.levelAfter > target {
                phoenix = true
            }
            lastDay = day
        }

        // Jahresringe: Jahre ab dem ersten Training in Rerack mit mind. 40 Kalenderwochen mit vollem Rerack-Training.
        if let first = rerackDays.first {
            var start = first
            while start <= engine.now {
                guard let end = calendar.date(byAdding: .year, value: 1, to: start) else { break }
                let weeks = Set(rerackDays.filter { $0 >= start && $0 < end }.map { engine.weekStart($0) })
                if weeks.count >= 40 { strongYears += 1 }
                start = end
            }

            // Jahrestag: ein Rerack-Training an Tag und Monat des ersten Rerack-Trainings, in einem späteren Jahr.
            let firstParts = calendar.dateComponents([.year, .month, .day], from: first)
            anniversary = rerackDays.contains { day in
                let parts = calendar.dateComponents([.year, .month, .day], from: day)
                return parts.month == firstParts.month && parts.day == firstParts.day && (parts.year ?? 0) > (firstParts.year ?? 0)
            }
        }
    }
}
