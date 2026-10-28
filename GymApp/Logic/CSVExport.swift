//
//  CSVExport.swift
//
//  Export aller abgeschlossenen Trainings als CSV-Datei (S6 aus dem Code-Review, „Fair & privat“).
//  Das Format entspricht dem Strong-Export (gleiche englische Spaltennamen), plus zwei Spalten
//  `Muscle` und `Equipment`. Dadurch lässt sich die Datei über „Aus Strong importieren“ wieder einlesen,
//  z. B. auf einem neuen iPhone, und eigene Übungen behalten ihre Muskelgruppe und ihr Gerät.
//  Getrennte Seiten (28.10.2026): Strong kennt keine Seiten. In `Weight`/`Reps` steht deshalb die
//  stärkere Seite als Standardwert, die Spalten `Weight Left` bis `Reps Right` enthalten beide Seiten
//  (nur bei getrennten Sätzen gefüllt). Der eigene Import liest sie wieder ein, andere Apps ignorieren sie.
//  Die Datei wird nur dorthin gespeichert, wo der Nutzer sie selbst ablegt. Nichts wird verschickt.
//

import Foundation
import SwiftUI
import UniformTypeIdentifiers

enum CSVExport {
    static let header = ["Date", "Workout Name", "Duration", "Exercise Name", "Set Order", "Weight", "Reps",
                         "Distance", "Seconds", "RPE", "Muscle", "Equipment",
                         "Weight Left", "Reps Left", "Weight Right", "Reps Right"]

    /// Eine Zeile pro erledigtem Satz, Trainings in zeitlicher Reihenfolge. Gewicht immer in kg.
    static func make(workouts: [Workout], exercises: [Exercise]) -> String {
        var equipmentByName: [String: String] = [:]
        for exercise in exercises {
            equipmentByName[exercise.name] = exercise.equipment
        }

        var lines = [header.joined(separator: ",")]
        let finished = workouts
            .filter { $0.finishedAt != nil }
            .sorted { $0.startedAt < $1.startedAt }
        for workout in finished {
            let date = dateFormatter.string(from: workout.startedAt)
            let duration = durationText(from: workout.startedAt, to: workout.finishedAt ?? workout.startedAt)
            for item in workout.orderedItems {
                for (number, set) in item.orderedSets.filter({ $0.done }).enumerated() {
                    let side = set.side
                    let standard = side.standard
                    let sideColumns = side.isSplit
                        ? [weightText(side.left.weight), "\(side.left.reps)", weightText(side.right.weight), "\(side.right.reps)"]
                        : ["", "", "", ""]
                    let row = [
                        date,
                        field(workout.title),
                        duration,
                        field(item.name),
                        "\(number + 1)",
                        weightText(standard.weight),
                        "\(standard.reps)",
                        "",
                        "",
                        "",
                        field(item.muscle),
                        field(equipmentByName[item.name] ?? "")
                    ] + sideColumns
                    lines.append(row.joined(separator: ","))
                }
            }
        }
        // Byte-Order-Mark vorne, damit Excel Umlaute richtig anzeigt. Der Import entfernt sie wieder.
        return "\u{FEFF}" + lines.joined(separator: "\n") + "\n"
    }

    /// Text sicher für eine CSV-Zelle machen.
    /// 1. Schutz vor Formel-Injection: Beginnt ein Text mit = + - @ (oder Tab/Zeilenumbruch), würden Excel
    ///    und Numbers ihn als Formel ausführen. Ein vorangestelltes `'` macht daraus normalen Text.
    ///    Der Import entfernt dieses `'` wieder (`StrongImport.unescape`).
    /// 2. Enthält der Text Komma, Anführungszeichen oder Zeilenumbruch, kommt er in Anführungszeichen,
    ///    und Anführungszeichen darin werden verdoppelt (RFC 4180).
    static func field(_ value: String) -> String {
        var text = value
        if let first = text.first, "=+-@\t".contains(first) || first.isNewline {
            text = "'" + text
        }
        if text.contains(where: { $0 == "," || $0 == "\"" || $0.isNewline }) {
            text = "\"" + text.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return text
    }

    /// Gewicht mit Punkt und ohne überflüssige Nullen: 60 → "60", 61,25 → "61.25".
    static func weightText(_ weight: Double) -> String {
        var text = String(format: "%.2f", weight)
        while text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(".") { text.removeLast() }
        return text
    }

    /// Wie bei Strong: „1h 8min“ oder „47min“.
    static func durationText(from start: Date, to end: Date) -> String {
        let minutes = max(0, Int(end.timeIntervalSince(start) / 60))
        let hours = minutes / 60
        return hours > 0 ? "\(hours)h \(minutes % 60)min" : "\(minutes)min"
    }

    /// Gleiches Format wie beim Import, damit Start-Zeitpunkte beim Wiedereinlesen exakt passen.
    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter
    }()

    /// Dateiname wie „Rerack-Export-2026-10-26.csv“ (App-Name aus `BuildInfo.appName`).
    static func fileName(now: Date = .now) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        let name = BuildInfo.appName.replacingOccurrences(of: " ", with: "-")
        return "\(name)-Export-\(formatter.string(from: now)).csv"
    }
}

/// Hülle für `.fileExporter`: Der Nutzer wählt selbst, wo die Datei gespeichert wird (Dateien, iCloud Drive …).
struct CSVDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.commaSeparatedText]

    var text: String

    init(text: String) {
        self.text = text
    }

    init(configuration: ReadConfiguration) throws {
        text = String(decoding: configuration.file.regularFileContents ?? Data(), as: UTF8.self)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}
