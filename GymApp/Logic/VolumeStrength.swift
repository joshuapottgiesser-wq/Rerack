//
//  VolumeStrength.swift
//
//  „Volumen und Kraft“ (Joshi, 02.11.2026): pro Muskelgruppe die Arbeitssätze pro Woche, wie oft sie pro Woche
//  trainiert wurde und wie sich die Kraft (geschätztes Maximum, e1RM) in derselben Zeit verändert hat.
//  Dazu Coach-Hinweise, die nur Regeln mit Studienbeleg verwenden (Quellen in `docs/ENTSCHEIDUNGEN.md`
//  → Volumen und Kraft):
//  - Mehr Wochensätze bringen mehr Kraft, aber mit stark abnehmendem Nutzen: ab etwa 4 Sätzen pro Woche
//    kaum noch messbar mehr (Pelland et al. 2024, Meta-Regression, 67 Studien, Preprint).
//  - Häufigeres Training hilft der Kraft (dort 1 → 2 Tage pro Woche ca. 12,7 → 17,3 % Zuwachs).
//  - Für Muskelaufbau helfen mehr Sätze länger, ebenfalls mit abnehmendem Nutzen.
//  Der Coach meldet sich nur bei Muskeln, deren Kraft stagniert, und schweigt sonst.
//

import Foundation

struct MuscleVolumeStrength: Identifiable {
    let muscle: String
    /// Durchschnittliche Arbeitssätze pro Woche im Zeitraum.
    let setsPerWeek: Double
    /// Durchschnittliche Trainingstage pro Woche, an denen der Muskel dran war.
    let daysPerWeek: Double
    /// Veränderung des e1RM als Anteil (0,05 = +5 %), Median der Übungen dieses Muskels.
    /// `nil` = zu wenig Daten (eine Übung braucht mindestens 4 Wochen mit Gewicht, früh und spät im Zeitraum).
    let strengthChange: Double?
    /// Übungen, die in `strengthChange` eingehen.
    let exerciseCount: Int

    var id: String { muscle }
}

struct VolumeHint: Identifiable, Equatable {
    enum Kind: Equatable {
        /// Kraft stagniert bei weniger als 4 Sätzen pro Woche: mehr Sätze.
        case moreSets
        /// Kraft stagniert trotz genug Sätzen bei höchstens einem Tag pro Woche: Sätze auf 2 Tage verteilen.
        case moreFrequency
    }

    let muscle: String
    let kind: Kind
    let text: String

    var id: String { muscle }
}

enum VolumeStrength {
    /// Mindestens so viele abgeschlossene Wochen werden ausgewertet (die laufende Woche zählt nicht, sie ist noch
    /// unvollständig). 12 statt 8 (Joshi, 02.11.2026): Kraft steigt bei Trainierten langsam, und das beste e1RM
    /// einer Woche schwankt um ein paar Prozent. Die Coach-Hinweise rechnen immer mit genau diesem Zeitraum.
    static let weeks = 12
    /// Ab hier bringt mehr Volumen für Kraft kaum noch etwas (Pelland et al. 2024).
    static let strengthSetsPlateau = 4.0
    /// Unter diesem Zuwachs im Zeitraum gilt die Kraft als stagnierend. Eigene Schwelle, kein Studienwert.
    static let stagnation = 0.01
    /// Sätze unter diesem Anteil des Top-Gewichts der Übung im Training gelten als Aufwärmen und zählen nicht.
    static let warmupShare = 0.5

    /// Arbeitssätze einer Übung in einem Training. Ohne Gewicht zählt jeder Satz.
    static func workingSets(_ item: ItemSnapshot) -> Int {
        guard let top = item.doneSets.map(\.side.standard.weight).max(), top > 0 else { return item.doneSets.count }
        return item.doneSets.filter { $0.side.standard.weight >= top * warmupShare }.count
    }

    /// Höchstens zwei Hinweise, Muskeln mit den wenigsten Sätzen zuerst. Leer = alles in Ordnung, Normalfall.
    static func hints(_ rows: [MuscleVolumeStrength]) -> [VolumeHint] {
        let stalled = rows
            .filter { ($0.strengthChange ?? 1) < stagnation }
            .sorted { $0.setsPerWeek < $1.setsPerWeek }
        var result: [VolumeHint] = []
        for row in stalled {
            let name = Names.show(row.muscle)
            let sets = Fmt.decimal(row.setsPerWeek)
            if row.setsPerWeek < strengthSetsPlateau {
                result.append(VolumeHint(muscle: row.muscle, kind: .moreSets,
                                         text: L("\(name): Ø \(sets) Sätze pro Woche und kaum Kraftzuwachs. Bis etwa 4 Sätze pro Woche bringt jeder Satz für die Kraft noch spürbar mehr.",
                                                 "\(name): avg. \(sets) sets a week and little strength gain. Up to about 4 sets a week, every set still adds noticeable strength.")))
            } else if row.daysPerWeek < 1.5 {
                result.append(VolumeHint(muscle: row.muscle, kind: .moreFrequency,
                                         text: L("\(name): genug Sätze, aber meist nur an einem Tag pro Woche. Für Kraft hilft es, dieselben Sätze auf 2 Tage zu verteilen.",
                                                 "\(name): enough sets, but mostly on one day a week. For strength, splitting the same sets over 2 days helps.")))
            }
            if result.count == 2 { break }
        }
        return result
    }
}

extension ProgressEngine {
    /// Volumen und Kraft pro Muskelgruppe über die letzten `weeks` abgeschlossenen Wochen (mindestens `VolumeStrength.weeks`).
    /// Nur Muskeln, die im Zeitraum trainiert wurden, in der Reihenfolge von `SeedData.muscles`.
    func volumeStrength(weeks: Int = VolumeStrength.weeks) -> [MuscleVolumeStrength] {
        Self.measure("Volumen und Kraft") { () -> [MuscleVolumeStrength] in
            let weekCount = max(weeks, VolumeStrength.weeks)
            let starts = Array(weeksBack(weekCount + 1).dropLast())
            var sets: [String: Int] = [:]
            var days: [String: Set<Date>] = [:]
            // Bestes e1RM pro Übung und Woche (Index im Zeitraum), dazu der Muskel der Übung.
            var best: [String: [Int: Double]] = [:]
            var muscleOf: [String: String] = [:]

            for (index, start) in starts.enumerated() {
                for workout in sessions(inWeekOf: start) {
                    let day = calendar.startOfDay(for: workout.startedAt)
                    for item in workout.items where !item.doneSets.isEmpty {
                        let count = VolumeStrength.workingSets(item)
                        sets[item.muscle, default: 0] += count
                        if count > 0 { days[item.muscle, default: []].insert(day) }
                        let top = item.doneSets.map(\.e1RM).max() ?? 0
                        guard top > 0 else { continue }
                        muscleOf[item.name] = item.muscle
                        let known = best[item.name]?[index] ?? 0
                        best[item.name, default: [:]][index] = max(known, top)
                    }
                }
            }

            // Kraft je Übung: Bestwert der ersten zwei Wochen mit Daten gegen den der letzten zwei.
            var changes: [String: [Double]] = [:]
            for (name, weeks) in best {
                let points = weeks.sorted { $0.key < $1.key }
                guard points.count >= 4, let first = points.first?.key, let last = points.last?.key,
                      first < weekCount / 2, last >= weekCount / 2,
                      let muscle = muscleOf[name] else { continue }
                let early = points.prefix(2).map { $0.value }.max() ?? 0
                let late = points.suffix(2).map { $0.value }.max() ?? 0
                guard early > 0 else { continue }
                changes[muscle, default: []].append(late / early - 1)
            }

            return SeedData.muscles.compactMap { muscle in
                let total = sets[muscle] ?? 0
                guard total > 0 else { return nil }
                let list = (changes[muscle] ?? []).sorted()
                let median: Double? = list.isEmpty ? nil : (list.count.isMultiple(of: 2)
                    ? (list[list.count / 2 - 1] + list[list.count / 2]) / 2
                    : list[list.count / 2])
                return MuscleVolumeStrength(muscle: muscle,
                                            setsPerWeek: Double(total) / Double(weekCount),
                                            daysPerWeek: Double(days[muscle]?.count ?? 0) / Double(weekCount),
                                            strengthChange: median,
                                            exerciseCount: list.count)
            }
        }
    }
}
