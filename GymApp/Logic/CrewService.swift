//
//  CrewService.swift
//
//  Crews über CloudKit (Joshi, 02.11.2026). Jede Crew ist eine eigene Zone in der privaten Datenbank der Person,
//  die sie gegründet hat, und wird als Ganzes geteilt (`CKShare(recordZoneID:)`). Alle anderen sehen dieselbe Zone
//  in ihrer geteilten Datenbank. Jeder schreibt nur seinen eigenen Eintrag, seine Feed-Einträge, Beiträge,
//  Kommentare und sein Anfeuern. Löschen fremder Kommentare und Beiträge darf nur, wer die Crew gegründet hat.
//  Kein eigener Server, kein Konto, kein Schlüssel in der App. Nicht live: Neu geladen wird beim Öffnen,
//  nach einem Training und beim Zurückkommen in die App.
//
//  Grenzen: Jeder mit dem Link kann beitreten und könnte mit einer veränderten App fremde Einträge ändern.
//  Für Freunde per Einladung reicht das, es gibt deshalb auch keine Preise. Zonen werden nie automatisch
//  gelöscht, nur durch „Crew auflösen“ (Apple-Forum: Aufräum-Routinen haben bei anderen geteilte Zonen zerstört).
//
//  `CKContainer` stürzt ab, wenn die Fähigkeit „iCloud“ fehlt. Deshalb fasst `isAvailable` CloudKit erst an,
//  wenn `CKSharingSupported` in der Info.plist steht (wie `HealthService`). Reihenfolge in Xcode: erst iCloud, dann der Schlüssel.
//

import CloudKit
import Foundation
import Observation
import SwiftData

@MainActor
@Observable
final class CrewService {
    static let shared = CrewService()

    static let maxMembers = 20
    private static let zonePrefix = "Crew-"
    private static let hasCrewsKey = "crewHasCrews"
    private static let blockedKey = "crewBlockedMembers"
    /// Einstellung „Zeigen, wenn ich trainiere“ (Crew & Privatsphäre). Standard aus.
    static let liveKey = "crewShareLive"

    private(set) var crews: [Crew] = []
    private(set) var isLoading = false
    private(set) var hasLoaded = false
    /// Nicht bei iCloud angemeldet oder iCloud eingeschränkt.
    private(set) var accountProblem = false
    private(set) var lastError: String?
    /// Einladung, die auf die Zustimmung wartet (`CrewInviteCard`).
    private(set) var pendingInvite: CKShare.Metadata?
    private(set) var isJoining = false
    private(set) var myID: String?
    private(set) var blocked: Set<String>

    @ObservationIgnored private var context: ModelContext?
    @ObservationIgnored private var lastRefresh: Date?

    private init() {
        blocked = Set(UserDefaults.standard.stringArray(forKey: Self.blockedKey) ?? [])
    }

    /// In Xcode eingerichtet? Ohne Schlüssel bleibt CloudKit unangetastet.
    var isAvailable: Bool {
        Bundle.main.object(forInfoDictionaryKey: "CKSharingSupported") as? Bool == true
    }

    private var container: CKContainer { CKContainer.default() }

    func configure(context: ModelContext) {
        self.context = context
    }

    private func database(_ crew: Crew) -> CKDatabase {
        crew.isOwner ? container.privateCloudDatabase : container.sharedCloudDatabase
    }

    // MARK: Laden

    func refresh() async {
        guard isAvailable, !isLoading else { return }
        isLoading = true
        defer {
            isLoading = false
            hasLoaded = true
        }
        do {
            guard try await container.accountStatus() == .available else {
                accountProblem = true
                crews = []
                return
            }
            accountProblem = false
            if myID == nil {
                myID = try await container.userRecordID().recordName
            }
            var loaded: [Crew] = []
            loaded += try await loadCrews(from: container.privateCloudDatabase, isOwner: true)
            loaded += try await loadCrews(from: container.sharedCloudDatabase, isOwner: false)
            crews = loaded.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            UserDefaults.standard.set(!crews.isEmpty, forKey: Self.hasCrewsKey)
            lastRefresh = .now
            lastError = nil
            await publishOwnProgress()
        } catch {
            lastError = L("Crews konnten gerade nicht geladen werden. Prüfe deine Verbindung.",
                          "Couldn't load crews right now. Check your connection.") + Self.detail(error)
        }
    }

    /// Freigaben in Crew & Privatsphäre geändert: Einträge mit oder ohne Werte neu schreiben.
    func sharingChanged() async {
        guard isAvailable, !crews.isEmpty else { return }
        await publishOwnProgress()
    }

    /// Training beginnt oder endet: Live-Status an die Crews schicken. Ohne Crew passiert nichts.
    func publishLiveStatus() async {
        guard isAvailable, !crews.isEmpty else { return }
        await publishOwnProgress()
    }

    /// Wer aus den Crews gerade trainiert (ohne dich selbst und ohne Blockierte), jede Person einmal.
    var liveMembers: [CrewMember] {
        var seen = Set<String>()
        return crews.flatMap(\.members)
            .filter { $0.id != myID && !blocked.contains($0.id) && $0.isLive() && seen.insert($0.id).inserted }
            .sorted { ($0.liveSince ?? .distantPast) > ($1.liveSince ?? .distantPast) }
    }

    /// Nach einem Training und beim Zurückkommen. Wer keine Crew hat, spricht nie mit CloudKit.
    func refreshIfHasCrews(minimumAge: TimeInterval = 0) async {
        guard isAvailable, UserDefaults.standard.bool(forKey: Self.hasCrewsKey) else { return }
        if let lastRefresh, Date.now.timeIntervalSince(lastRefresh) < minimumAge { return }
        await refresh()
    }

    private func loadCrews(from database: CKDatabase, isOwner: Bool) async throws -> [Crew] {
        var result: [Crew] = []
        for zone in try await database.allRecordZones() where zone.zoneID.zoneName.hasPrefix(Self.zonePrefix) {
            // Eine kaputte Crew soll die anderen nicht mitreißen.
            if let crew = try? await loadCrew(zoneID: zone.zoneID, database: database, isOwner: isOwner) {
                result.append(crew)
            }
        }
        return result
    }

    private func loadCrew(zoneID: CKRecordZone.ID, database: CKDatabase, isOwner: Bool) async throws -> Crew? {
        let shareID = CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: zoneID)
        guard let share = try await database.record(for: shareID) as? CKShare else { return nil }

        var members: [CrewMember] = []
        var events: [CrewEvent] = []
        var challenges: [CrewChallenge] = []
        var posts: [CrewPost] = []
        var cheers: [CrewCheer] = []
        var comments: [CrewComment] = []
        var challengeProgress: [CrewChallengeProgress] = []
        var token: CKServerChangeToken?
        var moreComing = true
        while moreComing {
            let changes = try await database.recordZoneChanges(inZoneWith: zoneID, since: token)
            for result in changes.modificationResultsByID.values {
                guard case .success(let modification) = result else { continue }
                let record = modification.record
                switch record.recordType {
                case RecordType.member: if let member = Self.member(from: record) { members.append(member) }
                case RecordType.event: if let event = Self.event(from: record) { events.append(event) }
                case RecordType.challenge: if let challenge = Self.challenge(from: record) { challenges.append(challenge) }
                case RecordType.post: if let post = Self.post(from: record) { posts.append(post) }
                case RecordType.cheer: if let cheer = Self.cheer(from: record) { cheers.append(cheer) }
                case RecordType.comment: if let comment = Self.comment(from: record) { comments.append(comment) }
                case RecordType.challengeProgress: if let entry = Self.challengeProgress(from: record) { challengeProgress.append(entry) }
                default: break
                }
            }
            token = changes.changeToken
            moreComing = changes.moreComing
        }
        let name = CrewNameFilter.display(share[CKShare.SystemFieldKey.title] as? String ?? "", fallback: "Crew")
        return Crew(zoneID: zoneID, isOwner: isOwner, share: share, name: name,
                    members: members, events: events, challenges: challenges,
                    posts: posts, cheers: cheers, comments: comments, challengeProgress: challengeProgress)
    }

    // MARK: Gründen, beitreten, verlassen

    /// Gibt zurück, ob es geklappt hat. Bei Fehlern steht der Grund in `lastError`.
    func createCrew(name: String, myName: String) async -> Bool {
        guard isAvailable else { return false }
        saveMyName(myName)
        let zone = CKRecordZone(zoneName: Self.zonePrefix + UUID().uuidString)
        let database = container.privateCloudDatabase
        var step = "account"
        do {
            guard try await container.accountStatus() == .available else {
                accountProblem = true
                return false
            }
            step = "zone"
            _ = try await database.save(zone)
            step = "share"
            let share = CKShare(recordZoneID: zone.zoneID)
            share[CKShare.SystemFieldKey.title] = CrewNameFilter.clean(name) as CKRecordValue
            // Beitreten per Link, jeder schreibt seine eigenen Einträge.
            share.publicPermission = .readWrite
            let result = try await database.modifyRecords(saving: [share], deleting: [])
            if case .failure(let error)? = result.saveResults[share.recordID] { throw error }
            UserDefaults.standard.set(true, forKey: Self.hasCrewsKey)
            await refresh()
            return true
        } catch {
            // Nur die gerade angelegte, noch nie geteilte Zone wegräumen.
            _ = try? await database.deleteRecordZone(withID: zone.zoneID)
            lastError = L("Die Crew konnte nicht angelegt werden. Prüfe deine Verbindung und iCloud.",
                          "Couldn't create the crew. Check your connection and iCloud.") + " [\(step)]" + Self.detail(error)
            return false
        }
    }

    /// Vom System: Jemand hat einen Einladungslink geöffnet. Beigetreten wird erst nach der Zustimmung.
    func received(invite metadata: CKShare.Metadata) {
        pendingInvite = metadata
    }

    func declineInvite() {
        pendingInvite = nil
    }

    func acceptInvite(myName: String) async {
        guard isAvailable, let metadata = pendingInvite else { return }
        saveMyName(myName)
        if metadata.share.participants.count >= Self.maxMembers {
            lastError = L("Diese Crew ist voll (\(Self.maxMembers) Leute).", "This crew is full (\(Self.maxMembers) people).")
            pendingInvite = nil
            return
        }
        isJoining = true
        defer { isJoining = false }
        do {
            _ = try await container.accept(metadata)
            pendingInvite = nil
            UserDefaults.standard.set(true, forKey: Self.hasCrewsKey)
            await refresh()
        } catch {
            lastError = L("Beitreten hat nicht geklappt. Öffne den Link noch einmal.",
                          "Joining didn't work. Open the link again.") + Self.detail(error)
        }
    }

    /// Verlassen: Erst die eigenen Einträge löschen, dann die eigene Teilnahme.
    func leave(_ crew: Crew) async {
        guard !crew.isOwner, let myID else { return }
        do {
            let database = container.sharedCloudDatabase
            _ = try await database.modifyRecords(saving: [], deleting: ownRecordIDs(in: crew, memberID: myID),
                                                 savePolicy: .changedKeys, atomically: false)
            // Die eigene Kopie der Freigabe löschen beendet die Teilnahme (laut Apple-Doku „Shared Records“).
            _ = try await database.modifyRecords(saving: [], deleting: [crew.share.recordID],
                                                 savePolicy: .changedKeys, atomically: false)
            crews.removeAll { $0.id == crew.id }
            UserDefaults.standard.set(!crews.isEmpty, forKey: Self.hasCrewsKey)
        } catch {
            lastError = L("Verlassen hat nicht geklappt. Versuch es gleich noch einmal.",
                          "Leaving didn't work. Try again in a moment.") + Self.detail(error)
        }
    }

    /// Auflösen löscht die Zone und damit die Crew für alle.
    func dissolve(_ crew: Crew) async {
        guard crew.isOwner else { return }
        do {
            _ = try await container.privateCloudDatabase.deleteRecordZone(withID: crew.zoneID)
            crews.removeAll { $0.id == crew.id }
            UserDefaults.standard.set(!crews.isEmpty, forKey: Self.hasCrewsKey)
        } catch {
            lastError = L("Auflösen hat nicht geklappt. Versuch es gleich noch einmal.",
                          "Dissolving didn't work. Try again in a moment.") + Self.detail(error)
        }
    }

    // MARK: Mitglieder

    /// Nur für die Person, die gegründet hat. Der Link bleibt gültig, siehe Grenzen oben.
    func remove(_ member: CrewMember, from crew: Crew) async {
        guard crew.isOwner, member.id != myID else { return }
        do {
            let share = crew.share
            if let participant = share.participants.first(where: { $0.userIdentity.userRecordID?.recordName == member.id }) {
                share.removeParticipant(participant)
                _ = try await database(crew).modifyRecords(saving: [share], deleting: [])
            }
            _ = try await database(crew).modifyRecords(saving: [], deleting: ownRecordIDs(in: crew, memberID: member.id),
                                                       savePolicy: .changedKeys, atomically: false)
            await refresh()
        } catch {
            lastError = L("Entfernen hat nicht geklappt. Versuch es gleich noch einmal.",
                          "Removing didn't work. Try again in a moment.") + Self.detail(error)
        }
    }

    /// Blenden gilt nur auf diesem iPhone. Die Person merkt davon nichts.
    func block(_ member: CrewMember) {
        blocked.insert(member.id)
        UserDefaults.standard.set(Array(blocked), forKey: Self.blockedKey)
    }

    /// Geht in die öffentliche Datenbank. Lesen darf das nur der Entwickler (CloudKit Dashboard einstellen).
    /// Enthält nur Namen, damit Joshi den Fall einordnen kann. Keine Trainingsdaten.
    func report(_ member: CrewMember, in crew: Crew) async -> Bool {
        let record = CKRecord(recordType: RecordType.report)
        record["crewName"] = crew.name as CKRecordValue
        record["memberName"] = member.name as CKRecordValue
        do {
            _ = try await container.publicCloudDatabase.save(record)
            return true
        } catch {
            lastError = L("Melden hat nicht geklappt. Versuch es gleich noch einmal.",
                          "Reporting didn't work. Try again in a moment.") + Self.detail(error)
            return false
        }
    }

    // MARK: Challenges

    /// Eigene Challenge (Design D). Gibt zurück, ob sie angelegt wurde.
    func create(metric: CrewChallengeMetric, target: Int, audience: CrewChallengeAudience, opponentID: String?,
                title: String, end: Date, in crew: Crew) async -> Bool {
        guard let myID else { return false }
        let now = Date.now
        let start = Calendar.current.startOfDay(for: now)
        let myName = CrewNameFilter.display(UserDefaults.standard.string(forKey: TogetherService.nameKey) ?? "",
                                            fallback: L("Mitglied", "Member"))
        let cleanTitle = CrewNameFilter.isTextAllowed(title) ? String(CrewNameFilter.cleanText(title).prefix(Self.maxChallengeTitle)) : ""
        let challenge = CrewChallenge(id: "ch-" + UUID().uuidString, template: nil, metric: metric,
                                      target: metric.stored(target: max(target, 1)), audience: audience,
                                      opponentID: audience == .duel ? opponentID : nil,
                                      customTitle: cleanTitle.isEmpty ? nil : cleanTitle,
                                      start: start, end: max(end, now.addingTimeInterval(3600)),
                                      startedBy: myName, startedByID: myID)
        let record = CKRecord(recordType: RecordType.challenge, recordID: CKRecord.ID(recordName: challenge.id, zoneID: crew.zoneID))
        record["metric"] = metric.rawValue as CKRecordValue
        record["target"] = NSNumber(value: challenge.target)
        record["audience"] = audience.rawValue as CKRecordValue
        record["opponentID"] = challenge.opponentID as NSString?
        record["title"] = challenge.customTitle as NSString?
        record["start"] = challenge.start as CKRecordValue
        record["end"] = challenge.end as CKRecordValue
        record["startedBy"] = myName as CKRecordValue
        record["startedByID"] = myID as CKRecordValue
        guard await save([record], in: crew) else { return false }
        update(crew) { $0.challenges.append(challenge) }
        // Eigenen Stand gleich schreiben, damit die Challenge nicht bei null steht.
        await publishOwnProgress()
        return true
    }

    /// Nur wer sie angelegt hat (oder wer die Crew gegründet hat) beendet sie vorzeitig.
    func canEnd(_ challenge: CrewChallenge, in crew: Crew) -> Bool {
        challenge.startedByID == myID || crew.isOwner
    }

    func endEarly(_ challenge: CrewChallenge, in crew: Crew) async {
        guard canEnd(challenge, in: crew) else { return }
        let attached = crew.challengeProgress.filter { $0.challengeID == challenge.id }.map(\.id)
        let ids = ([challenge.id] + (crew.isOwner ? attached : attached.filter { $0.hasSuffix(Self.shortHash(myID ?? "")) }))
            .map { CKRecord.ID(recordName: $0, zoneID: crew.zoneID) }
        guard await delete(ids, in: crew) else { return }
        update(crew) {
            $0.challenges.removeAll { $0.id == challenge.id }
            $0.challengeProgress.removeAll { $0.challengeID == challenge.id }
        }
    }

    static let maxChallengeTitle = 40

    // MARK: Feed

    /// Eigener Beitrag. `false`, wenn der Text leer ist, gefiltert wurde oder das Speichern scheiterte.
    func post(_ text: String, in crew: Crew) async -> Bool {
        guard let myID, CrewNameFilter.isTextAllowed(text) else { return false }
        let post = CrewPost(id: "po-" + UUID().uuidString, memberID: myID, text: CrewNameFilter.cleanText(text), createdAt: .now)
        let record = CKRecord(recordType: RecordType.post, recordID: CKRecord.ID(recordName: post.id, zoneID: crew.zoneID))
        record["memberID"] = post.memberID as CKRecordValue
        record["text"] = post.text as CKRecordValue
        record["createdAt"] = post.createdAt as CKRecordValue
        guard await save([record], in: crew) else { return false }
        update(crew) { $0.posts.append(post) }
        return true
    }

    /// Anfeuern an oder aus. Sofort sichtbar, bei einem Fehler wieder zurück.
    func toggleCheer(_ itemID: String, in crew: Crew) async {
        guard let myID else { return }
        let id = "cheer-" + Self.shortHash(itemID) + "-" + Self.shortHash(myID)
        let recordID = CKRecord.ID(recordName: id, zoneID: crew.zoneID)
        if crew.cheers.contains(where: { $0.id == id }) {
            update(crew) { $0.cheers.removeAll { $0.id == id } }
            if !(await delete([recordID], in: crew)) {
                update(crew) { $0.cheers.append(CrewCheer(id: id, itemID: itemID, memberID: myID)) }
            }
        } else {
            update(crew) { $0.cheers.append(CrewCheer(id: id, itemID: itemID, memberID: myID)) }
            let record = CKRecord(recordType: RecordType.cheer, recordID: recordID)
            record["itemID"] = itemID as CKRecordValue
            record["memberID"] = myID as CKRecordValue
            if !(await save([record], in: crew)) {
                update(crew) { $0.cheers.removeAll { $0.id == id } }
            }
        }
    }

    func comment(_ text: String, on itemID: String, in crew: Crew) async -> Bool {
        guard let myID, CrewNameFilter.isTextAllowed(text) else { return false }
        let comment = CrewComment(id: "co-" + UUID().uuidString, itemID: itemID, memberID: myID,
                                  text: CrewNameFilter.cleanText(text), createdAt: .now)
        let record = CKRecord(recordType: RecordType.comment, recordID: CKRecord.ID(recordName: comment.id, zoneID: crew.zoneID))
        record["itemID"] = itemID as CKRecordValue
        record["memberID"] = myID as CKRecordValue
        record["text"] = comment.text as CKRecordValue
        record["createdAt"] = comment.createdAt as CKRecordValue
        guard await save([record], in: crew) else { return false }
        update(crew) { $0.comments.append(comment) }
        return true
    }

    /// Eigene immer, fremde nur, wer die Crew gegründet hat.
    func canDelete(authorID: String, in crew: Crew) -> Bool {
        authorID == myID || crew.isOwner
    }

    func deletePost(_ post: CrewPost, in crew: Crew) async {
        guard canDelete(authorID: post.memberID, in: crew) else { return }
        // Anfeuern und Kommentare am Beitrag gehen mit.
        let attached = crew.cheers.filter { $0.itemID == post.id }.map(\.id) + crew.comments.filter { $0.itemID == post.id }.map(\.id)
        let ids = ([post.id] + (crew.isOwner ? attached : [])).map { CKRecord.ID(recordName: $0, zoneID: crew.zoneID) }
        guard await delete(ids, in: crew) else { return }
        update(crew) { $0.posts.removeAll { $0.id == post.id } }
    }

    func deleteComment(_ comment: CrewComment, in crew: Crew) async {
        guard canDelete(authorID: comment.memberID, in: crew) else { return }
        guard await delete([CKRecord.ID(recordName: comment.id, zoneID: crew.zoneID)], in: crew) else { return }
        update(crew) { $0.comments.removeAll { $0.id == comment.id } }
    }

    /// Meldet einen Text (Beitrag oder Kommentar). Geht wie `report(_:in:)` in die öffentliche Datenbank.
    func report(text: String, by authorName: String, in crew: Crew) async -> Bool {
        let record = CKRecord(recordType: RecordType.report)
        record["crewName"] = crew.name as CKRecordValue
        record["memberName"] = authorName as CKRecordValue
        record["text"] = text as CKRecordValue
        do {
            _ = try await container.publicCloudDatabase.save(record)
            return true
        } catch {
            lastError = L("Melden hat nicht geklappt. Versuch es gleich noch einmal.",
                          "Reporting didn't work. Try again in a moment.") + Self.detail(error)
            return false
        }
    }

    private func save(_ records: [CKRecord], in crew: Crew) async -> Bool {
        do {
            let result = try await database(crew).modifyRecords(saving: records, deleting: [])
            for record in records {
                if case .failure(let error)? = result.saveResults[record.recordID] { throw error }
            }
            return true
        } catch {
            lastError = L("Das hat gerade nicht geklappt. Prüfe deine Verbindung.",
                          "That didn't work right now. Check your connection.") + Self.detail(error)
            return false
        }
    }

    private func delete(_ ids: [CKRecord.ID], in crew: Crew) async -> Bool {
        do {
            _ = try await database(crew).modifyRecords(saving: [], deleting: ids, savePolicy: .changedKeys, atomically: false)
            return true
        } catch {
            lastError = L("Löschen hat gerade nicht geklappt. Prüfe deine Verbindung.",
                          "Deleting didn't work right now. Check your connection.") + Self.detail(error)
            return false
        }
    }

    private func update(_ crew: Crew, _ change: (inout Crew) -> Void) {
        guard let index = crews.firstIndex(where: { $0.id == crew.id }) else { return }
        change(&crews[index])
    }

    /// Kurzer, fester Schlüssel für Datensatz-Namen (CloudKit erlaubt höchstens 255 Zeichen).
    private static func shortHash(_ text: String) -> String {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in text.utf8 {
            hash = (hash ^ UInt64(byte)) &* 0x100000001b3
        }
        return String(hash, radix: 36)
    }

    // MARK: Eigenen Stand schreiben

    /// Schreibt nur Unterschiede. Fehler stören nicht: Beim nächsten Laden wird wieder verglichen.
    private func publishOwnProgress() async {
        guard let myID, !crews.isEmpty, let progress = makeProgress() else { return }
        // Genau so, wie andere den Namen lesen. Sonst würde bei jedem Laden neu geschrieben.
        let myName = CrewNameFilter.display(UserDefaults.standard.string(forKey: TogetherService.nameKey) ?? "",
                                            fallback: L("Mitglied", "Member"))

        for index in crews.indices {
            let crew = crews[index]
            let existing = crew.members.first { $0.id == myID }
            let joinedAt = existing?.joinedAt ?? .now
            let live = UserDefaults.standard.bool(forKey: Self.liveKey) ? TrainingSession.startedAt : nil
            let own = CrewMember(id: myID, name: myName, goal: progress.goal, done: progress.done, weekKey: progress.weekKey,
                                 streak: progress.streak, inComeback: progress.inComeback,
                                 lastTrained: progress.lastTrained, joinedAt: joinedAt, liveSince: live)
            var saving: [CKRecord] = []
            var progressUpdates: [CrewChallengeProgress] = []
            if existing != own {
                saving.append(Self.record(from: own, zoneID: crew.zoneID))
            }

            // Eigener Stand in laufenden (und gerade beendeten) eigenen Challenges.
            for challenge in crew.challenges where challenge.metric != nil && challenge.involves(myID)
                && Date.now.timeIntervalSince(challenge.end) < 86_400 {
                guard let metric = challenge.metric else { continue }
                var value = progress.value(of: metric, from: challenge.start, to: challenge.end)
                if metric == .cardio {
                    value = Double(await cardioMinutes(from: challenge.start, to: challenge.end))
                }
                let id = "cp-" + Self.shortHash(challenge.id) + "-" + Self.shortHash(myID)
                let known = crew.challengeProgress.first { $0.id == id }
                if known?.value != value {
                    let record = CKRecord(recordType: RecordType.challengeProgress, recordID: CKRecord.ID(recordName: id, zoneID: crew.zoneID))
                    record["challengeID"] = challenge.id as CKRecordValue
                    record["memberID"] = myID as CKRecordValue
                    record["value"] = NSNumber(value: value)
                    saving.append(record)
                    progressUpdates.append(CrewChallengeProgress(id: id, challengeID: challenge.id, memberID: myID, value: value))
                }
            }

            let wanted = progress.events(memberID: myID, since: joinedAt)
            let current = crew.events.filter { $0.memberID == myID }
            saving += wanted.filter { !current.contains($0) }.map { Self.record(from: $0, zoneID: crew.zoneID) }
            let wantedIDs = Set(wanted.map(\.id))
            let deleting = current.filter { !wantedIDs.contains($0.id) }
                .map { CKRecord.ID(recordName: $0.id, zoneID: crew.zoneID) }

            guard !saving.isEmpty || !deleting.isEmpty else { continue }
            let result = try? await database(crew).modifyRecords(saving: saving, deleting: deleting,
                                                                 savePolicy: .changedKeys, atomically: false)
            if result != nil {
                let updatedIDs = Set(progressUpdates.map(\.id))
                crews[index].challengeProgress.removeAll { updatedIDs.contains($0.id) }
                crews[index].challengeProgress += progressUpdates
                crews[index].members.removeAll { $0.id == myID }
                crews[index].members.append(own)
                // Zeitpunkt des ersten Erscheinens behalten, sonst springt die Reihenfolge im Feed.
                let postedAt = Dictionary(current.map { ($0.id, $0.postedAt) }, uniquingKeysWith: { first, _ in first })
                crews[index].events.removeAll { $0.memberID == myID }
                crews[index].events += wanted.map { event in
                    var copy = event
                    copy.postedAt = (postedAt[event.id] ?? nil) ?? .now
                    return copy
                }
            }
        }
    }

    /// Cardio-Minuten aus eigenen Einträgen und, wenn verbunden, aus Health.
    private func cardioMinutes(from start: Date, to end: Date) async -> Int {
        let interval = DateInterval(start: start, end: max(end, start))
        let manual = ActivityStore.shared.cardio(in: interval).reduce(0) { $0 + $1.minutes }
        let health = ActivityQuestTracker.shared.healthConnected ? await HealthService.shared.cardioMinutes(in: interval) : 0
        return manual + health
    }

    private func makeProgress() -> CrewProgress? {
        guard let context else { return nil }
        let descriptor = FetchDescriptor<Workout>(
            predicate: #Predicate<Workout> { $0.finishedAt != nil },
            sortBy: [SortDescriptor(\.startedAt)]
        )
        guard let finished = try? context.fetch(descriptor) else { return nil }
        let stored = UserDefaults.standard.integer(forKey: "weeklyGoal")
        let engine = ProgressCache.shared.engine(workouts: finished, weeklyGoal: stored > 0 ? stored : 3)
        return CrewProgress(engine: engine)
    }

    /// Technischer Grund hinter einer Fehlermeldung, für die Testphase sichtbar in der App (Joshi, 02.11.2026:
    /// „couldn't create the crew“ war ohne Grund nicht zu klären). Vor dem App-Store-Start nur noch in Debug-Builds.
    private static func detail(_ error: Error) -> String {
        let nsError = error as NSError
        var text = " (\(nsError.domain) \(nsError.code): \(nsError.localizedDescription))"
        if let partial = (error as? CKError)?.partialErrorsByItemID {
            for itemError in partial.values.prefix(3) {
                let inner = itemError as NSError
                text += " (\(inner.code): \(inner.localizedDescription))"
            }
        }
        return text
    }

    private func saveMyName(_ name: String) {
        UserDefaults.standard.set(CrewNameFilter.clean(name), forKey: TogetherService.nameKey)
    }

    private func ownRecordIDs(in crew: Crew, memberID: String) -> [CKRecord.ID] {
        let events = crew.events.filter { $0.memberID == memberID }.map { $0.id }
        let posts = crew.posts.filter { $0.memberID == memberID }.map { $0.id }
        let cheers = crew.cheers.filter { $0.memberID == memberID }.map { $0.id }
        let comments = crew.comments.filter { $0.memberID == memberID }.map { $0.id }
        let progress = crew.challengeProgress.filter { $0.memberID == memberID }.map { $0.id }
        return ([Self.memberRecordName(memberID)] + events + posts + cheers + comments + progress)
            .map { CKRecord.ID(recordName: $0, zoneID: crew.zoneID) }
    }

    // MARK: Datensätze

    private enum RecordType {
        static let member = "CrewMember"
        static let event = "CrewEvent"
        static let challenge = "CrewChallenge"
        static let report = "CrewReport"
        static let post = "CrewPost"
        static let cheer = "CrewCheer"
        static let comment = "CrewComment"
        static let challengeProgress = "CrewChallengeProgress"
    }

    private static func memberRecordName(_ id: String) -> String {
        "member-" + id
    }

    private static func record(from member: CrewMember, zoneID: CKRecordZone.ID) -> CKRecord {
        let record = CKRecord(recordType: RecordType.member,
                              recordID: CKRecord.ID(recordName: memberRecordName(member.id), zoneID: zoneID))
        record["memberID"] = member.id as CKRecordValue
        record["name"] = member.name as CKRecordValue
        record["goal"] = NSNumber(value: member.goal)
        record["done"] = NSNumber(value: member.done)
        record["weekKey"] = member.weekKey as CKRecordValue
        record["streak"] = NSNumber(value: member.streak)
        record["inComeback"] = NSNumber(value: member.inComeback ? 1 : 0)
        record["lastTrained"] = member.lastTrained as NSDate?
        record["joinedAt"] = member.joinedAt as CKRecordValue
        record["liveSince"] = member.liveSince as NSDate?
        return record
    }

    private static func member(from record: CKRecord) -> CrewMember? {
        guard let id = record["memberID"] as? String else { return nil }
        return CrewMember(
            id: id,
            name: CrewNameFilter.display(record["name"] as? String ?? "", fallback: L("Mitglied", "Member")),
            goal: min(max((record["goal"] as? NSNumber)?.intValue ?? 3, 1), 7),
            done: min(max((record["done"] as? NSNumber)?.intValue ?? 0, 0), 7),
            weekKey: record["weekKey"] as? String ?? "",
            streak: min(max((record["streak"] as? NSNumber)?.intValue ?? 0, 0), 999),
            inComeback: (record["inComeback"] as? NSNumber)?.intValue == 1,
            lastTrained: record["lastTrained"] as? Date,
            joinedAt: record["joinedAt"] as? Date ?? record.creationDate ?? .now,
            liveSince: record["liveSince"] as? Date
        )
    }

    private static func record(from event: CrewEvent, zoneID: CKRecordZone.ID) -> CKRecord {
        let record = CKRecord(recordType: RecordType.event, recordID: CKRecord.ID(recordName: event.id, zoneID: zoneID))
        record["memberID"] = event.memberID as CKRecordValue
        record["kind"] = event.kind.rawValue as CKRecordValue
        record["day"] = event.day as CKRecordValue
        record["count"] = NSNumber(value: event.count)
        record["title"] = event.title as NSString?
        record["minutes"] = event.minutes.map { NSNumber(value: $0) }
        record["sets"] = event.sets.map { NSNumber(value: $0) }
        record["exercise"] = event.exercise as NSString?
        record["weight"] = event.weight.map { NSNumber(value: $0) }
        record["reps"] = event.reps.map { NSNumber(value: $0) }
        return record
    }

    private static func event(from record: CKRecord) -> CrewEvent? {
        guard let memberID = record["memberID"] as? String,
              let kind = (record["kind"] as? String).flatMap(CrewEventKind.init(rawValue:)),
              let day = record["day"] as? Date else { return nil }
        // Werte von fremden iPhones begrenzen, Namen und Übungen wie Namen filtern.
        let title = (record["title"] as? String).flatMap { CrewNameFilter.isTextAllowed($0) ? String($0.prefix(40)) : nil }
        let exercise = (record["exercise"] as? String).flatMap { CrewNameFilter.isTextAllowed($0) ? String($0.prefix(60)) : nil }
        return CrewEvent(id: record.recordID.recordName, memberID: memberID, kind: kind, day: day,
                         count: min(max((record["count"] as? NSNumber)?.intValue ?? 1, 1), 99),
                         title: title,
                         minutes: (record["minutes"] as? NSNumber).map { min(max($0.intValue, 1), 600) },
                         sets: (record["sets"] as? NSNumber).map { min(max($0.intValue, 0), 300) },
                         exercise: exercise,
                         weight: (record["weight"] as? NSNumber).map { min(max($0.doubleValue, 0), InputLimits.maxWeight) },
                         reps: (record["reps"] as? NSNumber).map { min(max($0.intValue, 1), InputLimits.maxReps) },
                         postedAt: record.creationDate)
    }

    private static func post(from record: CKRecord) -> CrewPost? {
        guard let memberID = record["memberID"] as? String, let text = record["text"] as? String,
              CrewNameFilter.isTextAllowed(text) else { return nil }
        return CrewPost(id: record.recordID.recordName, memberID: memberID, text: CrewNameFilter.cleanText(text),
                        createdAt: record["createdAt"] as? Date ?? record.creationDate ?? .now)
    }

    private static func cheer(from record: CKRecord) -> CrewCheer? {
        guard let itemID = record["itemID"] as? String, let memberID = record["memberID"] as? String else { return nil }
        return CrewCheer(id: record.recordID.recordName, itemID: itemID, memberID: memberID)
    }

    private static func comment(from record: CKRecord) -> CrewComment? {
        guard let itemID = record["itemID"] as? String, let memberID = record["memberID"] as? String,
              let text = record["text"] as? String, CrewNameFilter.isTextAllowed(text) else { return nil }
        return CrewComment(id: record.recordID.recordName, itemID: itemID, memberID: memberID,
                           text: CrewNameFilter.cleanText(text),
                           createdAt: record["createdAt"] as? Date ?? record.creationDate ?? .now)
    }

    private static func challenge(from record: CKRecord) -> CrewChallenge? {
        let template = (record["template"] as? String).flatMap(CrewChallengeTemplate.init(rawValue:))
        let metric = (record["metric"] as? String).flatMap(CrewChallengeMetric.init(rawValue:))
        guard template != nil || metric != nil,
              let start = record["start"] as? Date, let end = record["end"] as? Date else { return nil }
        let title = (record["title"] as? String).flatMap { CrewNameFilter.isTextAllowed($0) ? String($0.prefix(maxChallengeTitle)) : nil }
        return CrewChallenge(id: record.recordID.recordName, template: template, metric: metric,
                             target: min(max((record["target"] as? NSNumber)?.doubleValue ?? 1, 1), 10_000_000),
                             audience: (record["audience"] as? String).flatMap(CrewChallengeAudience.init(rawValue:)) ?? .crew,
                             opponentID: record["opponentID"] as? String,
                             customTitle: title,
                             start: start, end: end,
                             startedBy: CrewNameFilter.display(record["startedBy"] as? String ?? "", fallback: L("Mitglied", "Member")),
                             startedByID: record["startedByID"] as? String)
    }

    private static func challengeProgress(from record: CKRecord) -> CrewChallengeProgress? {
        guard let challengeID = record["challengeID"] as? String, let memberID = record["memberID"] as? String else { return nil }
        let value = (record["value"] as? NSNumber)?.doubleValue ?? 0
        return CrewChallengeProgress(id: record.recordID.recordName, challengeID: challengeID, memberID: memberID,
                                     value: min(max(value.isFinite ? value : 0, 0), 10_000_000))
    }
}
