//
//  StrongImport.swift
//
//  Import eines Strong-Exports (CSV). Die Datei ist die einzige fremde Eingabe der App und wird
//  deshalb vorsichtig gelesen: unbekannte Zeilen werden übersprungen, Zahlen geprüft, Gewicht und
//  Wiederholungen über `InputLimits` begrenzt. Ablauf: `parse` → Vorschau → `run` → Rekorde neu.
//

import Foundation
import SwiftData

/// Import eines Strong-Exports (CSV, eine Zeile pro Satz). Läuft komplett auf dem iPhone, nichts wird verschickt.
///
/// Gegen einen echten Export geprüft (deutsche App-Sprache, 26.10.2026):
/// Kopfzeile `Datum,Workout-Name,Dauer,Name der Übung,Reihenfolge festlegen,Gewicht,Wiederh.,Entfernung,Sekunden,RPE`,
/// Komma als Trennzeichen, Datum `yyyy-MM-dd HH:mm:ss`, Dauer wie `1h 8min`, `47min` oder `4.320h 7min`,
/// Satztypen `1…n`, `W` (Aufwärmen), `D` (Drop), `F` (Versagen). Englische Exporte heißen `Date,Workout Name,…`.
/// Die Einheit steht nicht in der Datei, sie kommt aus der Strong-Einstellung.
enum StrongImport {

    enum WeightUnit: String, CaseIterable, Identifiable {
        case kg, lbs
        var id: String { rawValue }
        var factor: Double { self == .kg ? 1 : 0.45359237 }
    }

    struct ParsedSet {
        let exercise: String
        let weight: Double
        let reps: Int
        /// Nur in Dateien aus dem eigenen CSV-Export (Spalten `Muscle`, `Equipment`). Strong hat sie nicht.
        var muscle: String? = nil
        var equipment: String? = nil
        /// Getrennte Seiten, nur aus dem eigenen Export (Spalten `Weight Left` … `Reps Right`).
        var sides: (leftWeight: Double, leftReps: Int, rightWeight: Double, rightReps: Int)? = nil
    }

    struct ParsedWorkout {
        let title: String
        let startedAt: Date
        let duration: TimeInterval
        let sets: [ParsedSet]
    }

    struct Preview {
        let workouts: [ParsedWorkout]
        let warmupsSkipped: Int
        let invalidRowsSkipped: Int
        let durationsEstimated: Int
        /// Datei kommt aus dem eigenen CSV-Export der App (erkennbar an der Spalte `Muscle`), nicht aus Strong.
        let isAppExport: Bool

        var setCount: Int { workouts.reduce(0) { $0 + $1.sets.count } }
        var firstDate: Date? { workouts.map(\.startedAt).min() }
        var lastDate: Date? { workouts.map(\.startedAt).max() }
        /// Übungsnamen, wie sie in der App gespeichert werden (nach der Zuordnung).
        var exerciseNames: Set<String> { Set(workouts.flatMap { $0.sets.map { StrongImport.targetName(for: $0.exercise) } }) }
    }

    struct Result {
        let imported: Int
        let duplicates: Int
        let newExercises: Int
    }

    enum ParseError: Error {
        case empty
        case unknownFormat
        case noWorkouts
    }

    /// Längere Trainings gelten als in Strong nicht beendet, ihre Dauer wird geschätzt.
    static let maxPlausibleDuration: TimeInterval = 4 * 3600

    /// Größte Datei, die gelesen wird (S3 aus dem Code-Review). Joshis echter Export mit 336 Trainings
    /// ist deutlich kleiner. Eine viel größere Datei würde komplett in den Speicher geladen und könnte
    /// die App einfrieren oder abstürzen lassen.
    static let maxFileBytes = 20 * 1024 * 1024

    /// Längste Übungs- und Trainingsnamen, wie bei eigenen Übungen und Trainingsnamen in der App.
    static let maxNameLength = 40

    // MARK: Einlesen

    static func parse(_ raw: String) throws -> Preview {
        let text = raw.hasPrefix("\u{FEFF}") ? String(raw.dropFirst()) : raw
        guard let firstLine = text.split(whereSeparator: \.isNewline).first else { throw ParseError.empty }
        // Trennzeichen raten: Strong schreibt Kommas, eine in Excel umgespeicherte Datei oft Semikolons.
        let delimiter: Character = firstLine.filter { $0 == ";" }.count > firstLine.filter { $0 == "," }.count ? ";" : ","
        let rows = csvRows(text, delimiter: delimiter)
        guard let header = rows.first, rows.count > 1 else { throw ParseError.empty }
        guard let columns = Columns(header: header) else { throw ParseError.unknownFormat }

        var order: [String] = []
        var groups: [String: (title: String, start: Date, durationText: String, sets: [ParsedSet])] = [:]
        var warmups = 0
        var invalid = 0

        // Jede Zeile ist ein Satz. Zeilen mit gleichem Startzeitpunkt und gleichem Trainingsnamen gehören
        // zu einem Training (`key`). Die Reihenfolge der Trainings bleibt wie in der Datei (`order`).
        // Zu kurze Zeilen werden still übersprungen.
        for row in rows.dropFirst() where row.count > columns.maxIndex {
            let dateText = row[columns.date].trimmingCharacters(in: .whitespaces)
            guard let start = parseDate(dateText) else { invalid += 1; continue }
            // Namen auf 40 Zeichen kürzen, sonst zerschießt ein überlanger Name das Layout.
            let exercise = String(unescape(row[columns.exercise].trimmingCharacters(in: .whitespaces)).prefix(maxNameLength))
            guard !exercise.isEmpty, exercise.caseInsensitiveCompare("Rest Timer") != .orderedSame else { invalid += 1; continue }

            let setType = row[columns.setOrder].trimmingCharacters(in: .whitespaces).uppercased()
            if setType == "W" { warmups += 1; continue }

            guard let repsValue = number(row[columns.reps]), repsValue >= 1 else { invalid += 1; continue }
            let weight = max(number(row[columns.weight]) ?? 0, 0)

            let title = String(unescape(row[columns.workout].trimmingCharacters(in: .whitespaces)).prefix(maxNameLength))
            // Zusatzspalten aus dem eigenen Export. Fehlen sie oder ist die Zeile kürzer, bleibt es bei nil.
            func extra(_ index: Int?) -> String? {
                guard let index, row.indices.contains(index) else { return nil }
                let value = unescape(row[index].trimmingCharacters(in: .whitespaces))
                return value.isEmpty ? nil : value
            }
            let key = dateText + "|" + title
            if groups[key] == nil {
                order.append(key)
                groups[key] = (title.isEmpty ? "Strong" : title, start, row[columns.duration], [])
            }
            // Beide Seiten nur übernehmen, wenn alle vier Werte da und gültig sind. Sonst gilt `Weight`/`Reps`.
            var sides: (leftWeight: Double, leftReps: Int, rightWeight: Double, rightReps: Int)? = nil
            if let lw = extra(columns.leftWeight).flatMap(number), let lr = extra(columns.leftReps).flatMap(number),
               let rw = extra(columns.rightWeight).flatMap(number), let rr = extra(columns.rightReps).flatMap(number),
               lr >= 1, rr >= 1 {
                sides = (max(lw, 0), Int(lr.rounded()), max(rw, 0), Int(rr.rounded()))
            }
            groups[key]?.sets.append(ParsedSet(exercise: exercise, weight: weight, reps: Int(repsValue.rounded()),
                                               muscle: extra(columns.muscle), equipment: extra(columns.equipment),
                                               sides: sides))
        }

        var estimated = 0
        let workouts: [ParsedWorkout] = order.compactMap { key in
            guard let group = groups[key], !group.sets.isEmpty else { return nil }
            var duration = parseDuration(group.durationText)
            if duration == nil || duration! <= 0 || duration! > maxPlausibleDuration {
                estimated += 1
                // Etwa 4 Minuten pro Satz, zwischen 20 Minuten und 2 Stunden.
                duration = min(max(Double(group.sets.count) * 240, 20 * 60), 120 * 60)
            }
            return ParsedWorkout(title: group.title, startedAt: group.start, duration: duration!, sets: group.sets)
        }
        guard !workouts.isEmpty else { throw ParseError.noWorkouts }
        return Preview(workouts: workouts, warmupsSkipped: warmups, invalidRowsSkipped: invalid,
                       durationsEstimated: estimated, isAppExport: columns.muscle != nil)
    }

    /// Macht den Schutz vor Formel-Injection aus `CSVExport.field` rückgängig:
    /// `'=Name` wird wieder zu `=Name`. Andere Texte bleiben, wie sie sind.
    static func unescape(_ text: String) -> String {
        guard text.count >= 2, text.first == "'", let second = text.dropFirst().first,
              "=+-@\t".contains(second) || second.isNewline else { return text }
        return String(text.dropFirst())
    }

    /// Spaltenpositionen. Erkennt deutsche und englische Kopfzeilen, sonst die feste Strong-Reihenfolge.
    private struct Columns {
        let date, workout, duration, exercise, setOrder, weight, reps: Int
        /// Nur im eigenen CSV-Export vorhanden.
        let muscle: Int?
        let equipment: Int?
        /// Getrennte Seiten, nur im eigenen CSV-Export vorhanden.
        let leftWeight, leftReps, rightWeight, rightReps: Int?
        var maxIndex: Int { [date, workout, duration, exercise, setOrder, weight, reps].max() ?? 0 }

        init?(header: [String]) {
            let names = header.map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
            func find(_ options: [String]) -> Int? { names.firstIndex { options.contains($0) } }
            let found = [
                find(["date", "datum"]),
                find(["workout name", "workout-name"]),
                find(["duration", "dauer"]),
                find(["exercise name", "name der übung"]),
                find(["set order", "reihenfolge festlegen"]),
                find(["weight", "gewicht"]),
                find(["reps", "wiederh."])
            ]
            let index: [Int]
            if found.allSatisfy({ $0 != nil }) {
                index = found.map { $0! }
            } else if names.count >= 7 {
                // Andere App-Sprache: Strong behält die Reihenfolge der ersten sieben Spalten bei.
                index = [0, 1, 2, 3, 4, 5, 6]
            } else {
                return nil
            }
            date = index[0]
            workout = index[1]
            duration = index[2]
            exercise = index[3]
            setOrder = index[4]
            weight = index[5]
            reps = index[6]
            muscle = find(["muscle", "muskelgruppe"])
            equipment = find(["equipment", "gerät"])
            leftWeight = find(["weight left"])
            leftReps = find(["reps left"])
            rightWeight = find(["weight right"])
            rightReps = find(["reps right"])
        }
    }

    /// Einfacher CSV-Leser mit Anführungszeichen nach RFC 4180.
    // Kleiner Zustandsautomat, Zeichen für Zeichen:
    // - in Anführungszeichen: alles ist Text, `""` steht für ein einzelnes `"`
    // - außerhalb: Trennzeichen beendet ein Feld, Zeilenumbruch beendet eine Zeile
    // `pending` merkt sich ein Zeichen, das nach einem schließenden `"` schon gelesen wurde.
    // `\r\n` ist in Swift ein einziges Zeichen, deshalb der eigene Vergleich.
    private static func csvRows(_ text: String, delimiter: Character) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var inQuotes = false
        var iterator = text.makeIterator()
        var pending: Character? = nil

        while true {
            let char: Character
            if let waiting = pending {
                char = waiting
                pending = nil
            } else if let next = iterator.next() {
                char = next
            } else {
                break
            }
            if inQuotes {
                if char == "\"" {
                    if let next = iterator.next() {
                        if next == "\"" { field.append("\"") } else { inQuotes = false; pending = next }
                    } else {
                        inQuotes = false
                    }
                } else {
                    field.append(char)
                }
            } else if char == "\"" {
                inQuotes = true
            } else if char == delimiter {
                row.append(field); field = ""
            } else if char == "\n" || char == "\r\n" || char == "\r" {
                row.append(field); field = ""
                if !(row.count == 1 && row[0].isEmpty) { rows.append(row) }
                row = []
            } else {
                field.append(char)
            }
        }
        if !field.isEmpty || !row.isEmpty {
            row.append(field)
            rows.append(row)
        }
        return rows
    }

    private static let dateFormatters: [DateFormatter] = ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm"].map {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = $0
        return formatter
    }

    private static func parseDate(_ text: String) -> Date? {
        for formatter in dateFormatters {
            if let date = formatter.date(from: text) { return date }
        }
        return nil
    }

    private static func number(_ text: String) -> Double? {
        let cleaned = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard !cleaned.isEmpty, let value = Double(cleaned), value.isFinite else { return nil }
        return value
    }

    private static let hoursPattern = try? NSRegularExpression(pattern: "([0-9][0-9.,]*)\\s*h")
    private static let minutesPattern = try? NSRegularExpression(pattern: "([0-9]+)\\s*m")

    /// `1h 8min`, `47min`, `2h 38m`, `4.320h 7min` (Punkt als Tausendertrennzeichen).
    static func parseDuration(_ text: String) -> TimeInterval? {
        let range = NSRange(text.startIndex..., in: text)
        func capture(_ regex: NSRegularExpression?) -> String? {
            guard let regex, let match = regex.firstMatch(in: text, range: range),
                  let r = Range(match.range(at: 1), in: text) else { return nil }
            return String(text[r])
        }
        var seconds: TimeInterval = 0
        var found = false
        if let hours = capture(hoursPattern), let value = Double(hours.filter(\.isNumber)) {
            seconds += value * 3600; found = true
        }
        if let minutes = capture(minutesPattern), let value = Double(minutes) {
            seconds += value * 60; found = true
        }
        return found ? seconds : nil
    }

    // MARK: Übungen zuordnen

    /// Strong-Namen, die es in der App-Bibliothek schon gibt. Alles andere wird als eigene Übung angelegt.
    private static let libraryMap: [String: String] = [
        "bench press (barbell)": "Bankdrücken",
        "incline bench press (dumbbell)": "Schrägbankdrücken",
        "butterfly": "Butterfly", "chest fly (machine)": "Butterfly", "pec deck (machine)": "Butterfly",
        "chest dip": "Dips", "triceps dip": "Dips",
        "pull up": "Klimmzüge",
        "bent over row (barbell)": "Langhantelrudern",
        "lat pulldown (cable)": "Latzug", "lat pulldown (machine)": "Latzug",
        "t bar row": "T-Bar-Rudern",
        "face pull (cable)": "Face Pulls",
        "squat (barbell)": "Kniebeuge",
        "leg press": "Beinpresse", "leg press (machine)": "Beinpresse",
        "romanian deadlift (barbell)": "Rumänisches Kreuzheben",
        "deadlift (barbell)": "Kreuzheben",
        "standing calf raise (machine)": "Wadenheben", "seated calf raise (machine)": "Wadenheben",
        "leg extension (machine)": "Beinstrecker",
        "lying leg curl (machine)": "Beinbeuger", "seated leg curl (machine)": "Beinbeuger", "leg curl (machine)": "Beinbeuger",
        "overhead press (dumbbell)": "Schulterdrücken", "seated overhead press (dumbbell)": "Schulterdrücken",
        "shoulder press (dumbbell)": "Schulterdrücken",
        "lateral raise (dumbbell)": "Seitheben",
        "bicep curl (dumbbell)": "Bizepscurls",
        "preacher curl (barbell)": "Scottcurls",
        "hammer curl (dumbbell)": "Hammercurls",
        "triceps extension (cable)": "Trizepsstrecken über Kopf",
        "triceps pushdown (cable - straight bar)": "Trizepsdrücken", "triceps pushdown (cable - rope)": "Trizepsdrücken",
        "plank": "Plank",
        "cable crunch": "Kabel-Crunches",
        // Seit 08.11.2026 in der Bibliothek. „chin up“ ging vorher auf „Klimmzüge“.
        "bench press (dumbbell)": "Kurzhantel-Bankdrücken",
        "incline bench press (barbell)": "Schrägbankdrücken mit Langhantel",
        "chest press (machine)": "Brustpresse",
        "cable crossover": "Flys am Kabelzug", "cable fly": "Flys am Kabelzug", "chest fly (cable)": "Flys am Kabelzug",
        "chest fly (dumbbell)": "Kurzhantel-Flys", "fly (dumbbell)": "Kurzhantel-Flys",
        "push up": "Liegestütze",
        "bent over one arm row (dumbbell)": "Kurzhantelrudern", "bent over row (dumbbell)": "Kurzhantelrudern", "dumbbell row": "Kurzhantelrudern",
        "seated row (cable)": "Rudern am Kabelzug", "seated cable row": "Rudern am Kabelzug",
        "seated row (machine)": "Rudern an der Maschine", "iso-lateral row (machine)": "Rudern an der Maschine",
        "chin up": "Klimmzüge im Untergriff",
        "shrug (barbell)": "Shrugs",
        "back extension": "Hyperextensions", "hyperextension": "Hyperextensions",
        "front squat (barbell)": "Frontkniebeuge",
        "hack squat": "Hackenschmidt-Kniebeuge", "hack squat (machine)": "Hackenschmidt-Kniebeuge",
        "bulgarian split squat": "Bulgarische Kniebeuge", "bulgarian split squat (dumbbell)": "Bulgarische Kniebeuge",
        "lunge (dumbbell)": "Ausfallschritte", "walking lunge (dumbbell)": "Ausfallschritte", "lunge": "Ausfallschritte",
        "goblet squat": "Goblet Squat", "goblet squat (kettlebell)": "Goblet Squat", "goblet squat (dumbbell)": "Goblet Squat",
        "hip thrust (barbell)": "Hip Thrust", "hip thrust": "Hip Thrust",
        "sumo deadlift (barbell)": "Sumo-Kreuzheben",
        "trap bar deadlift": "Trap-Bar-Kreuzheben",
        "hip abductor (machine)": "Abduktoren-Maschine",
        "hip adductor (machine)": "Adduktoren-Maschine",
        "overhead press (barbell)": "Schulterdrücken mit Langhantel", "strict military press (barbell)": "Schulterdrücken mit Langhantel", "military press (barbell)": "Schulterdrücken mit Langhantel",
        "shoulder press (machine)": "Schulterdrücken an der Maschine", "overhead press (machine)": "Schulterdrücken an der Maschine",
        "arnold press (dumbbell)": "Arnold Press",
        "lateral raise (cable)": "Seitheben am Kabelzug",
        "reverse fly (machine)": "Reverse Butterfly", "rear delt fly (machine)": "Reverse Butterfly",
        "front raise (dumbbell)": "Frontheben",
        "upright row (barbell)": "Aufrechtes Rudern",
        "bench press - close grip (barbell)": "Enges Bankdrücken", "close grip bench press (barbell)": "Enges Bankdrücken",
        "bicep curl (barbell)": "Langhantelcurls",
        "bicep curl (cable)": "Curls am Kabelzug",
        "concentration curl (dumbbell)": "Konzentrationscurls", "concentration curl": "Konzentrationscurls",
        "skullcrusher (barbell)": "Skullcrusher", "lying triceps extension (barbell)": "Skullcrusher",
        "triceps kickback (dumbbell)": "Trizeps-Kickbacks", "kickback (dumbbell)": "Trizeps-Kickbacks",
        "crunch": "Crunches",
        "hanging leg raise": "Hängendes Beinheben",
        "russian twist": "Russian Twists",
        "ab wheel": "Bauchroller"
    ]

    static func targetName(for strongName: String) -> String {
        let trimmed = strongName.trimmingCharacters(in: .whitespaces)
        return libraryMap[trimmed.lowercased()] ?? trimmed
    }

    /// Wie `targetName`, aber eine Übung, die es schon genau unter dem Strong-Namen gibt (eigene Übung aus einem
    /// früheren Import, bevor sie in der Bibliothek war), bleibt bei diesem Namen. Sonst würde ein neuer Import
    /// den Verlauf derselben Übung auf zwei Namen verteilen. `known` = vorhandene Übungen, Schlüssel klein geschrieben.
    static func targetName(for strongName: String, known: [String: String]) -> String {
        let trimmed = strongName.trimmingCharacters(in: .whitespaces)
        if known[trimmed.lowercased()] != nil { return trimmed }
        return targetName(for: trimmed)
    }

    /// Strong-Namen (klein geschrieben), die auf diese Bibliotheks-Übung abgebildet werden.
    static func strongNames(for libraryName: String) -> [String] {
        libraryMap.filter { $0.value == libraryName }.map(\.key)
    }

    /// Muskelgruppe aus dem Namen. Reihenfolge zählt: spezifische Muster zuerst
    /// (z. B. „Leg Curl“ ist Beine, nicht Arme; „Iso-Lateral Row“ ist Rücken, nicht Schultern).
    private static let muscleRules: [(muscle: String, pattern: NSRegularExpression?)] = [
        ("Beine", "leg curl|leg extension|hamstring|nordic"),
        ("Rumpf", "crunch|plank|leg raise|sit ?up|\\bab\\b|\\babs\\b|core|^wurf|running|treadmill"),
        ("Arme", "curl|tricep|trizeps|kickback|pushdown|skull|bezeps|bizeps|forearm|unterarm|cbum"),
        ("Schultern", "lateral raise|seitheben|overhead|shoulder|schulter|face pull|reverse fly|rear delt|y raise|front raise|upright|push ?press|joystick"),
        ("Rücken", "row|rudern|pull ?up|chin ?up|pulldown|latzug|deadlift|kreuzheben|t ?bar|pullover|überzüge|back extension|shrug|landmine"),
        ("Brust", "bench|bank|chest|brust|fly|flys|butterfly|buterfly|dip|push ?up|pec"),
        ("Beine", "squat|kniebeuge|leg |leg$|lunge|split|calf|wade|hip ab|hip ad|hack|glute|step ?up|jump|sprung|beinarbeit|snatch")
    ].map { ($0.0, try? NSRegularExpression(pattern: $0.1, options: [.caseInsensitive])) }

    static func muscle(for name: String) -> String {
        let range = NSRange(name.startIndex..., in: name)
        for rule in muscleRules where rule.pattern?.firstMatch(in: name, range: range) != nil {
            return rule.muscle
        }
        return "Sonstiges"
    }

    static func equipment(for name: String) -> String {
        let s = name.lowercased()
        if s.contains("(barbell)") || s.contains("langhantel") { return "Langhantel" }
        if s.contains("(dumbbell)") || s.hasPrefix("db ") || s.contains("kurzhantel") { return "Kurzhantel" }
        if s.contains("cable") || s.contains("kabel") { return "Kabelzug" }
        let bodyweight = ["pull up", "push up", "chin up", "dip", "nordic", "jump", "sprung", "leg raise", "plank"]
        if bodyweight.contains(where: { s.contains($0) }) || s == "back extension" || s == "crunch" { return "Körpergewicht" }
        return "Maschine"
    }

    // MARK: Übernehmen

    /// Schlüssel für doppelte Trainings: gleicher Start (auf die Sekunde) und gleicher Name.
    private static func key(start: Date, title: String) -> String {
        "\(Int(start.timeIntervalSince1970))|\(title)"
    }

    /// Wie viele Trainings aus der Vorschau schon in der App sind (z. B. nach einem zweiten Import).
    @MainActor
    static func duplicateCount(_ preview: Preview, context: ModelContext) -> Int {
        let existing = Set(((try? context.fetch(FetchDescriptor<Workout>())) ?? []).map { key(start: $0.startedAt, title: $0.title) })
        return preview.workouts.filter { existing.contains(key(start: $0.startedAt, title: $0.title)) }.count
    }

    @MainActor
    // Übernimmt die Vorschau in die Datenbank. Doppelte Trainings (gleicher Start und Name) werden
    // übersprungen, unbekannte Übungen als eigene Übungen angelegt, danach alle Rekorde neu berechnet.
    static func run(_ preview: Preview, unit: WeightUnit, removeDemo: Bool, context: ModelContext) -> Result {
        // Eigene Sicherungen bekommen eine andere Markierung als Strong-Daten. Sonst würde
        // „Strong-Import entfernen“ nach einem Wiederherstellen alle eigenen Trainings löschen.
        let tag = preview.isAppExport ? backupTag : sourceTag
        if removeDemo {
            let demo = (try? context.fetch(FetchDescriptor<Workout>(predicate: #Predicate<Workout> { $0.isDemo }))) ?? []
            demo.forEach { context.delete($0) }
        }

        // Vorhandene Trainings nach Start + Name. Trainings aus einem Import, bevor es die Markierung
        // `importSource` gab, werden beim erneuten Import nachträglich markiert, damit sie sich entfernen lassen.
        var existingByKey: [String: Workout] = [:]
        for workout in (try? context.fetch(FetchDescriptor<Workout>())) ?? [] where !workout.isDemo || !removeDemo {
            existingByKey[key(start: workout.startedAt, title: workout.title)] = workout
        }
        var existing = Set(existingByKey.keys)
        let library = (try? context.fetch(FetchDescriptor<Exercise>())) ?? []
        var muscles: [String: String] = [:]
        for exercise in library { muscles[exercise.name.lowercased()] = exercise.muscle }

        var imported = 0
        var duplicates = 0
        var newExercises = 0

        for parsed in preview.workouts {
            let workoutKey = key(start: parsed.startedAt, title: parsed.title)
            guard !existing.contains(workoutKey) else {
                duplicates += 1
                // Nur bei echten Strong-Dateien: Ein doppeltes Training aus der eigenen Sicherung ist
                // ein eigenes Training und darf nicht als Strong-Import markiert werden.
                if !preview.isAppExport, let old = existingByKey[workoutKey], old.importSource == nil, !old.isDemo {
                    old.importSource = sourceTag
                }
                continue
            }
            existing.insert(workoutKey)

            let workout = Workout(title: parsed.title, startedAt: parsed.startedAt)
            workout.importSource = tag
            context.insert(workout)

            // Sätze nach Übung gruppieren, Reihenfolge wie in Strong.
            var itemsByName: [String: WorkoutExercise] = [:]
            var setOffset: TimeInterval = 0
            let spacing = parsed.duration / Double(max(parsed.sets.count, 1))

            for set in parsed.sets {
                let name = targetName(for: set.exercise, known: muscles)
                if muscles[name.lowercased()] == nil {
                    // Aus dem eigenen Export kommen Muskelgruppe und Gerät mit, sonst aus dem Namen schätzen.
                    // Nur bekannte Werte übernehmen, alles andere wird geschätzt.
                    let muscle = set.muscle.flatMap { validMuscles.contains($0) ? $0 : nil } ?? muscle(for: name)
                    let gear = set.equipment.flatMap { validEquipment.contains($0) ? $0 : nil } ?? equipment(for: set.exercise)
                    let exercise = Exercise(name: name, muscle: muscle, equipment: gear, isCustom: true)
                    exercise.importSource = tag
                    context.insert(exercise)
                    muscles[name.lowercased()] = muscle
                    newExercises += 1
                }
                let item: WorkoutExercise
                if let existingItem = itemsByName[name] {
                    item = existingItem
                } else {
                    item = WorkoutExercise(order: itemsByName.count, name: name, muscle: muscles[name.lowercased()] ?? "Sonstiges")
                    workout.items.append(item)
                    itemsByName[name] = item
                }
                setOffset += spacing
                func convert(_ value: Double) -> Double {
                    InputLimits.weight(((value * unit.factor) * 100).rounded() / 100)
                }
                let entry = SetEntry(
                    index: item.sets.count,
                    weight: convert(set.weight),
                    reps: InputLimits.reps(set.reps),
                    done: true,
                    completedAt: parsed.startedAt.addingTimeInterval(setOffset)
                )
                if let sides = set.sides {
                    entry.weight = convert(sides.leftWeight)
                    entry.reps = InputLimits.reps(sides.leftReps)
                    entry.rightWeight = convert(sides.rightWeight)
                    entry.rightReps = InputLimits.reps(sides.rightReps)
                }
                item.sets.append(entry)
            }
            workout.finishedAt = parsed.startedAt.addingTimeInterval(parsed.duration)
            imported += 1
        }

        try? context.save()
        let finished = (try? context.fetch(FetchDescriptor<Workout>(predicate: #Predicate<Workout> { $0.finishedAt != nil }))) ?? []
        RecordRecalculator.recompute(finished)
        try? context.save()

        return Result(imported: imported, duplicates: duplicates, newExercises: newExercises)
    }

    /// Markierung für alles, was aus Strong kommt.
    static let sourceTag = "strong"
    /// Markierung für Trainings aus einer eigenen Sicherung (CSV-Export der App).
    static let backupTag = "backup"

    private static let validMuscles = Set(SeedData.muscles + ["Sonstiges"])
    /// Gleiche Liste wie in `CustomExerciseSheet.equipmentOptions`.
    private static let validEquipment: Set<String> = ["Langhantel", "Kurzhantel", "Maschine", "Kabelzug", "Körpergewicht", "Sonstiges"]

    /// Entfernt alle Trainings aus dem Strong-Import. Eigene Trainings bleiben.
    /// Beim Import angelegte Übungen werden nur gelöscht, wenn sie nirgends mehr vorkommen
    /// (kein Training, keine Vorlage). Gibt die Zahl der entfernten Trainings zurück.
    @MainActor
    @discardableResult
    static func removeImported(context: ModelContext) -> Int {
        let tag = sourceTag
        let marked = (try? context.fetch(FetchDescriptor<Workout>(predicate: #Predicate<Workout> { $0.importSource != nil }))) ?? []
        let imported = marked.filter { $0.importSource == tag }
        guard !imported.isEmpty else { return 0 }
        imported.forEach { context.delete($0) }
        try? context.save()

        var stillUsed = Set(((try? context.fetch(FetchDescriptor<WorkoutExercise>())) ?? []).map { $0.name.lowercased() })
        for template in (try? context.fetch(FetchDescriptor<WorkoutTemplate>())) ?? [] {
            stillUsed.formUnion(template.exerciseNames.map { $0.lowercased() })
        }
        let exercises = (try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate<Exercise> { $0.importSource != nil }))) ?? []
        for exercise in exercises where exercise.importSource == tag && !stillUsed.contains(exercise.name.lowercased()) {
            context.delete(exercise)
        }

        let finished = (try? context.fetch(FetchDescriptor<Workout>(predicate: #Predicate<Workout> { $0.finishedAt != nil }))) ?? []
        RecordRecalculator.recompute(finished)
        try? context.save()
        return imported.count
    }
}
