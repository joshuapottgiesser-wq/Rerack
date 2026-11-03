//
//  TogetherService.swift
//
//  Train Together über SharePlay (Joshi, 02.11.2026). Jedes iPhone speichert sein Training ganz normal in
//  SwiftData. Über die Sitzung laufen nur der gemeinsame Plan und der eigene Stand. Bricht die Verbindung ab,
//  trainiert jeder weiter, und beim Wiederverbinden gleichen sich die Pläne an (`TogetherPlan`).
//
//  Grundregel: Eine fremde Änderung löscht nie etwas, woran du gerade arbeitest. Eine Übung mit erledigten
//  Sätzen oder im offenen Lift-Fenster bleibt und gilt ab dann als „nur für dich“.
//
//  Ablauf: Das System liefert auf allen iPhones eine Sitzung, auch bei der Person, die eingeladen hat.
//  `configure` sucht das laufende Training oder legt eines an und tritt bei. Ohne die Xcode-Fähigkeit
//  „Group Activities“ kommt nie eine Sitzung an, der Rest der App merkt davon nichts.
//

import Combine
import CoreTransferable
import Foundation
import GroupActivities
import Observation
import SwiftData
import SwiftUI
import UIKit

/// Die Einladung. Trägt nur den Namen des Trainings, der Plan kommt danach über die Sitzung.
struct TrainTogetherActivity: GroupActivity, Transferable {
    static let activityIdentifier = "de.joshi.gymapp.train-together"

    /// Gespeicherter Name des Trainings, für alle, die dafür ein neues Training anlegen.
    var title: String

    var metadata: GroupActivityMetadata {
        var metadata = GroupActivityMetadata()
        metadata.title = L("Zusammen trainieren", "Train together")
        metadata.subtitle = Names.show(title)
        metadata.type = .generic
        return metadata
    }
}

@MainActor
@Observable
final class TogetherService {
    static let shared = TogetherService()

    /// Einstellungen (`@AppStorage`). Der Name geht nur an die Leute in der Sitzung.
    static let nameKey = "togetherName"
    static let showWeightsKey = "togetherShowWeights"
    static let maxNameLength = 20

    enum Connection: Equatable {
        /// Keine Sitzung.
        case off
        case waiting
        case connected
        /// Sitzung vorbei, das Training läuft aber noch.
        case ended
    }

    private(set) var connection: Connection = .off
    private(set) var partners: [TogetherPartner] = []
    /// Übungen, die nur auf diesem iPhone im Training sind und nicht zum gemeinsamen Plan gehören.
    private(set) var localOnly: Set<String> = []
    /// Name der Person, die gerade ihren Satz beendet hat. Kurz gesetzt für „Du bist dran“.
    private(set) var turnFrom: String?
    /// Chat dieser Sitzung, älteste zuerst. Nur im Speicher.
    private(set) var chat: [TogetherChatMessage] = []
    /// Neue Nachrichten, seit der Chat zuletzt offen war.
    private(set) var unreadChat = 0

    var isInSession: Bool {
        connection == .waiting || connection == .connected
    }

    @ObservationIgnored private var session: GroupSession<TrainTogetherActivity>?
    @ObservationIgnored private var messenger: GroupSessionMessenger?
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var turnTask: Task<Void, Never>?
    @ObservationIgnored private var plan = TogetherPlan()
    /// Kennung dieses iPhones für die Stempel im Plan.
    private let replica = UUID().uuidString
    @ObservationIgnored private var workout: Workout?
    @ObservationIgnored private var context: ModelContext?
    @ObservationIgnored private var coordinator: WorkoutCoordinator?
    /// Übung im offenen Lift-Fenster (wird nie von außen gelöscht).
    @ObservationIgnored private var currentExercise: String?
    @ObservationIgnored private var restEnd: Date?
    /// Ab hier räumt `WorkoutFlowView.finish` offene Übungen weg. Das darf nicht beim anderen ankommen.
    @ObservationIgnored private var finishing = false

    private init() {}

    // MARK: Sitzung

    /// Läuft, solange die App offen ist. Das System liefert hier jede neue Sitzung.
    func listen(context: ModelContext, coordinator: WorkoutCoordinator) async {
        self.context = context
        self.coordinator = coordinator
        for await session in TrainTogetherActivity.sessions() {
            configure(session)
        }
    }

    private func configure(_ new: GroupSession<TrainTogetherActivity>) {
        session?.leave()
        closeSession()
        guard let context else {
            new.leave()
            return
        }
        let target = runningWorkout(context) ?? makeWorkout(title: new.activity.title, context: context)
        // Nach einem Verbindungsabbruch beim selben Training bleiben Plan und Partner erhalten.
        if workout !== target {
            plan = TogetherPlan()
            localOnly = []
            partners = []
            chat = []
            unreadChat = 0
        }
        for index in partners.indices {
            partners[index].connected = false
        }
        workout = target
        finishing = false
        plan.applyLocal(sharedExercises(of: target), replica: replica)

        session = new
        messenger = GroupSessionMessenger(session: new)
        connection = .waiting
        observe(new)
        new.join()
        // Der andere sieht und spürt „Du bist dran“ nur, solange die App offen ist.
        UIApplication.shared.isIdleTimerDisabled = true

        // Kurz warten: Kommt die Sitzung aus dem Teilen-Fenster, ist das noch nicht ganz zu,
        // und SwiftUI kann kein zweites Fenster darüberlegen.
        let coordinator = coordinator
        Task {
            try? await Task.sleep(nanoseconds: 500_000_000)
            coordinator?.present(target)
        }
    }

    private func observe(_ new: GroupSession<TrainTogetherActivity>) {
        guard let messenger else { return }
        tasks = [
            Task { [weak self] in
                for await state in new.$state.values {
                    self?.handle(state: state, of: new)
                }
            },
            Task { [weak self] in
                for await participants in new.$activeParticipants.values {
                    self?.handle(participants: participants, of: new)
                }
            },
            Task { [weak self] in
                for await (other, _) in messenger.messages(of: TogetherPlan.self) {
                    self?.receive(plan: other)
                }
            },
            Task { [weak self] in
                for await (status, context) in messenger.messages(of: TogetherStatus.self) {
                    self?.receive(status: status, from: context.source.id)
                }
            },
            Task { [weak self] in
                for await (message, _) in messenger.messages(of: TogetherChatMessage.self) {
                    self?.receive(chat: message)
                }
            }
        ]
    }

    private func handle(state: GroupSession<TrainTogetherActivity>.State, of new: GroupSession<TrainTogetherActivity>) {
        guard session === new else { return }
        switch state {
        case .joined:
            connection = .connected
            sendAll()
        case .invalidated:
            // Verbindung weg: Das Training läuft weiter, Partner bleiben für den Abschluss stehen.
            closeSession()
            for index in partners.indices {
                partners[index].connected = false
            }
            connection = partners.isEmpty ? .off : .ended
        default:
            break
        }
    }

    private func handle(participants: Set<Participant>, of new: GroupSession<TrainTogetherActivity>) {
        guard session === new else { return }
        let others = Set(participants.map(\.id)).subtracting([new.localParticipant.id])
        for index in partners.indices {
            partners[index].connected = others.contains(partners[index].id)
        }
        let known = Set(partners.map(\.id))
        let joined = others.subtracting(known)
        partners += joined.map { TogetherPartner(id: $0, status: nil, connected: true) }
        // Wer neu oder zurück ist, braucht den aktuellen Stand. Doppelte Nachrichten schaden nicht.
        sendAll()
    }

    /// Sitzung verlassen („Sitzung verlassen“, Abschluss, Verwerfen). Das Training selbst bleibt, wie es ist,
    /// nur der Bezug zu den anderen ist weg. Übungen nur für dich gehören beim nächsten Einladen wieder zum Plan.
    func leave() {
        saveRecord()
        session?.leave()
        closeSession()
        turnTask?.cancel()
        turnFrom = nil
        plan = TogetherPlan()
        partners = []
        localOnly = []
        chat = []
        unreadChat = 0
        workout = nil
        currentExercise = nil
        restEnd = nil
        finishing = false
        connection = .off
    }

    /// Trennt nur die Verbindung. Plan und Partner bleiben, falls dieselbe Sitzung gleich wiederkommt.
    private func closeSession() {
        tasks.forEach { $0.cancel() }
        tasks = []
        messenger = nil
        session = nil
        UIApplication.shared.isIdleTimerDisabled = false
    }

    /// Beim Zurückkommen in die App: Stand abgleichen, im Hintergrund kommen Nachrichten nicht zuverlässig an.
    func sceneBecameActive() {
        guard isInSession else { return }
        sendAll()
    }

    // MARK: Chat

    /// Schickt eine Nachricht an alle in der Sitzung. `false`, wenn sie leer ist oder gefiltert wurde.
    @discardableResult
    func sendChat(_ text: String) -> Bool {
        guard isInSession, CrewNameFilter.isTextAllowed(text) else { return false }
        let name = Self.cleanName(UserDefaults.standard.string(forKey: Self.nameKey) ?? "")
        var message = TogetherChatMessage(id: UUID(), name: name, text: CrewNameFilter.cleanText(text), sentAt: .now)
        send(message)
        message.mine = true
        chat.append(message)
        return true
    }

    func markChatRead() {
        unreadChat = 0
    }

    private func receive(chat message: TogetherChatMessage) {
        // Fremde Texte genauso filtern wie eigene, doppelte (Wiederholung nach Abbruch) ignorieren.
        guard CrewNameFilter.isTextAllowed(message.text), !chat.contains(where: { $0.id == message.id }) else { return }
        var incoming = message
        incoming.mine = false
        incoming.name = CrewNameFilter.display(message.name, fallback: L("Partner", "Partner"))
        incoming.text = CrewNameFilter.cleanText(message.text)
        chat.append(incoming)
        unreadChat += 1
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    // MARK: Eigenes Training

    /// Übung nur für dich: Vor dem Hinzufügen aufrufen, dann geht sie nie in den gemeinsamen Plan.
    func markLocalOnly(_ name: String) {
        localOnly.insert(name)
    }

    /// Die Übungen im Training haben sich geändert (`TogetherSync`).
    func localPlanChanged() {
        guard isInSession, !finishing, let workout, !workout.isDeleted else { return }
        let names = Set(workout.items.map(\.name))
        if !localOnly.isSubset(of: names) {
            localOnly.formIntersection(names)
        }
        if plan.applyLocal(sharedExercises(of: workout), replica: replica) {
            send(plan)
        }
    }

    /// Sätze haben sich geändert (`TogetherSync`).
    func localProgressChanged() {
        sendStatus()
    }

    func setCurrentExercise(_ name: String?) {
        currentExercise = name
        sendStatus()
    }

    func setRestEnd(_ end: Date?) {
        restEnd = end
        sendStatus()
    }

    /// Name oder „Gewichte zeigen“ wurde geändert.
    func settingsChanged() {
        sendStatus()
    }

    /// Vor dem Aufräumen in `WorkoutFlowView.finish`.
    func workoutWillFinish() {
        finishing = true
    }

    /// Training abgeschlossen. Die Sitzung bleibt bis „Weiter“ im Abschluss offen, damit die Zahlen
    /// des anderen noch ankommen.
    func workoutDidFinish() {
        currentExercise = nil
        restEnd = nil
        sendStatus()
        saveRecord()
    }

    // MARK: Empfangen

    private func receive(plan other: TogetherPlan) {
        guard !finishing else { return }
        if plan.merge(other) {
            applyPlanToWorkout()
        }
        // Haben sich Nachrichten gekreuzt, fehlt dem anderen noch etwas von uns.
        if plan != other {
            send(plan)
        }
    }

    private func receive(status: TogetherStatus, from id: UUID) {
        let index: Int
        if let found = partners.firstIndex(where: { $0.id == id }) {
            index = found
        } else {
            partners.append(TogetherPartner(id: id, status: nil, connected: true))
            index = partners.count - 1
        }
        let old = partners[index].status
        if let old, status.sentAt < old.sentAt { return }
        partners[index].status = status
        // Dieselbe Person kommt nach einem Abbruch mit neuer Kennung zurück. Den alten Eintrag ersetzen.
        partners.removeAll { $0.id != id && !$0.connected && $0.status?.name == status.name }

        guard !finishing, !status.finished,
              let at = status.lastSetAt, at != old?.lastSetAt, abs(at.timeIntervalSinceNow) < 20,
              let exercise = status.lastSetExercise, exercise == currentExercise,
              let partner = partners.first(where: { $0.id == id }) else { return }
        announceTurn(from: partner.name)
    }

    private func announceTurn(from name: String) {
        Haptics.success()
        turnFrom = name
        UIAccessibility.post(notification: .announcement, argument: L("\(name) ist fertig, du bist dran", "\(name) is done, your turn"))
        turnTask?.cancel()
        turnTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            guard !Task.isCancelled else { return }
            self?.turnFrom = nil
        }
    }

    /// Bringt das Training auf den Stand des Plans.
    private func applyPlanToWorkout() {
        guard let workout, !workout.isDeleted, let context = workout.modelContext else { return }
        let live = plan.live
        let liveNames = Set(live.map(\.name))
        // Hat jemand eine eigene Übung auch hinzugefügt, ist sie ab jetzt gemeinsam.
        if !localOnly.isDisjoint(with: liveNames) {
            localOnly.subtract(liveNames)
        }

        withAnimation(.snappy) {
            for item in Array(workout.items)
            where !liveNames.contains(item.name) && !localOnly.contains(item.name) && plan.knows(item.name) {
                if item.isStarted || item.name == currentExercise {
                    localOnly.insert(item.name)
                } else {
                    workout.items.removeAll { $0 === item }
                    context.delete(item)
                }
            }

            let present = Set(workout.items.map(\.name))
            let missing = live.filter { !present.contains($0.name) }
            if !missing.isEmpty {
                // Jeder startet mit seinen eigenen Werten vom letzten Mal.
                let history = finishedWorkouts(context)
                for exercise in missing {
                    workout.items.append(WorkoutBuilder.makeItem(order: workout.items.count, name: exercise.name,
                                                                 muscle: exercise.muscle, history: history))
                }
            }

            reorder(workout, live: live)
        }
        try? context.save()
        Haptics.tap()
        // Fenster minimiert: `TogetherSync` läuft dann nicht, der Plan muss trotzdem stimmen.
        localPlanChanged()
    }

    /// Gemeinsame Übungen in Planreihenfolge. Übungen nur für dich behalten ihren Platz.
    private func reorder(_ workout: Workout, live: [TogetherExercise]) {
        let ordered = workout.orderedItems
        let first = Dictionary(ordered.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        let shared = live.compactMap { first[$0.name] }
        let liveNames = Set(live.map(\.name))
        var next = shared.makeIterator()
        var seen = Set<String>()
        let result: [WorkoutExercise] = ordered.map { item in
            guard !localOnly.contains(item.name), liveNames.contains(item.name), seen.insert(item.name).inserted else {
                return item
            }
            return next.next() ?? item
        }
        workout.renumber(result)
    }

    // MARK: Senden

    private func sendAll() {
        send(plan)
        sendStatus()
    }

    private func sendStatus() {
        guard isInSession, let status = makeStatus() else { return }
        send(status)
    }

    /// Fehler stören nicht: Beim nächsten Abgleich geht der aktuelle Stand ohnehin noch einmal raus.
    private func send<Message: Codable>(_ message: Message) {
        guard let messenger else { return }
        Task {
            try? await messenger.send(message)
        }
    }

    private func makeStatus() -> TogetherStatus? {
        guard let workout, !workout.isDeleted else { return nil }
        let done = workout.items.flatMap { item in
            item.sets.filter(\.done).map { (exercise: item.name, set: $0) }
        }
        let latest = done.max { ($0.set.completedAt ?? .distantPast) < ($1.set.completedAt ?? .distantPast) }
        let current = workout.items.first { $0.name == currentExercise }
        let defaults = UserDefaults.standard
        return TogetherStatus(
            name: Self.cleanName(defaults.string(forKey: Self.nameKey) ?? ""),
            exercise: current?.name,
            doneSets: current?.doneSets.count ?? 0,
            totalSets: current?.sets.count ?? 0,
            restEnd: restEnd,
            totalDoneSets: done.count,
            records: done.filter { $0.set.isRecord }.count,
            lastSetAt: latest?.set.completedAt,
            lastSetExercise: latest?.exercise,
            lastSet: defaults.bool(forKey: Self.showWeightsKey) ? latest?.set.side.text : nil,
            finished: finishing,
            sentAt: .now
        )
    }

    static func cleanName(_ name: String) -> String {
        String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxNameLength))
    }

    // MARK: Hilfen

    /// Gemeinsame Übungen des Trainings, jeder Name einmal.
    private func sharedExercises(of workout: Workout) -> [TogetherExercise] {
        var seen = Set<String>()
        return workout.orderedItems
            .filter { !localOnly.contains($0.name) && seen.insert($0.name).inserted }
            .map { TogetherExercise(name: $0.name, muscle: $0.muscle) }
    }

    /// Partner im Verlauf festhalten. Nur abgeschlossene Trainings.
    private func saveRecord() {
        guard finishing, let workout, !workout.isDeleted, workout.finishedAt != nil else { return }
        TogetherStore.shared.save(partners: partners, workoutStart: workout.startedAt)
    }

    private func runningWorkout(_ context: ModelContext) -> Workout? {
        var descriptor = FetchDescriptor<Workout>(
            predicate: #Predicate<Workout> { $0.finishedAt == nil },
            sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    private func finishedWorkouts(_ context: ModelContext) -> [Workout] {
        let descriptor = FetchDescriptor<Workout>(
            predicate: #Predicate<Workout> { $0.finishedAt != nil },
            sortBy: [SortDescriptor(\.startedAt)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    private func makeWorkout(title: String, context: ModelContext) -> Workout {
        let trimmed = String(title.prefix(40))
        let workout = Workout(title: trimmed.isEmpty ? "Freies Training" : trimmed)
        context.insert(workout)
        try? context.save()
        return workout
    }
}
