//
//  TogetherStore.swift
//
//  Merkt sich, mit wem ein Training zusammen war, für den Verlauf. Eigene kleine JSON-Datei statt SwiftData,
//  damit Train Together keine neue Schema-Version braucht (wie `ActivityStore`). Schlüssel ist die Startzeit
//  des Trainings in Sekunden. Nicht im CSV-Export. Liegt in Application Support und bleibt auf dem iPhone.
//

import Foundation

/// Eine Person aus einem gemeinsamen Training, wie sie im Verlauf steht.
struct TogetherRecord: Codable, Hashable {
    var name: String
    var sets: Int
    var records: Int
}

@MainActor
final class TogetherStore {
    static let shared = TogetherStore()

    private var records: [String: [TogetherRecord]] = [:]
    private let fileURL: URL

    private init() {
        let base = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                 appropriateFor: nil, create: true))
            ?? FileManager.default.temporaryDirectory
        fileURL = base.appendingPathComponent("together.json")
        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode([String: [TogetherRecord]].self, from: data) {
            records = decoded
        }
    }

    func save(partners: [TogetherPartner], workoutStart: Date) {
        let entries = partners.compactMap { partner -> TogetherRecord? in
            guard let status = partner.status else { return nil }
            return TogetherRecord(name: partner.name, sets: status.totalDoneSets, records: status.records)
        }
        guard !entries.isEmpty else { return }
        records[Self.key(workoutStart)] = entries
        if let data = try? JSONEncoder().encode(records) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    func partners(workoutStart: Date) -> [TogetherRecord] {
        records[Self.key(workoutStart)] ?? []
    }

    private static func key(_ date: Date) -> String {
        String(Int(date.timeIntervalSince1970))
    }
}
