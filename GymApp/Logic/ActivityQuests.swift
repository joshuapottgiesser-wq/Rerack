//
//  ActivityQuests.swift
//
//  Wochen-Quests außerhalb des Gyms (Joshi, 27.10.2026): Cardio und Schritte.
//  Daten kommen aus Apple Health (nur lesen) und, für Cardio, aus eigenen Einträgen (`ActivityStore`).
//  Ist eine Quest erreicht, wird sie in `ActivityStore` gespeichert, die XP rechnet danach `XPLedger`.
//
//  Apple Health ist optional: Ohne Freigabe, ohne Capability „HealthKit“ oder ohne den Text
//  `NSHealthShareUsageDescription` in der Info.plist fragt die App gar nicht erst und Cardio geht
//  nur per Hand. Ohne diesen Text würde die Abfrage die App sonst abstürzen lassen.
//

import Foundation
import HealthKit
import Observation

/// Die Quests außerhalb des Trainings. Gleich in jeder Woche.
enum ActivityQuest: String, CaseIterable {
    case cardio
    case steps

    /// Cardio: so viele Einheiten mit mindestens `cardioMinutes` Minuten.
    static let cardioSessions = 2
    static let cardioMinutes = 20
    /// Schritte: an so vielen Tagen mindestens `stepsPerDay`.
    static let stepDays = 4
    static let stepsPerDay = 8_000

    var xp: Int {
        switch self {
        case .cardio: return 75
        case .steps: return 50
        }
    }

    var target: Int {
        switch self {
        case .cardio: return Self.cardioSessions
        case .steps: return Self.stepDays
        }
    }

    var title: String {
        switch self {
        case .cardio:
            return L("\(Self.cardioSessions)× Cardio, je mind. \(Self.cardioMinutes) Min.",
                     "\(Self.cardioSessions)× cardio, \(Self.cardioMinutes)+ min each")
        case .steps:
            let steps = Fmt.int(Self.stepsPerDay)
            return L("An \(Self.stepDays) Tagen \(steps) Schritte", "\(steps) steps on \(Self.stepDays) days")
        }
    }
}

/// Liest Cardio-Trainings und Schritte aus Apple Health. Schreibt nichts.
@MainActor
final class HealthService {
    static let shared = HealthService()

    private let store = HKHealthStore()

    /// Cardio-Arten aus Apple Health, die für die Quest zählen. Krafttraining zählt bewusst nicht.
    private let cardioTypes: Set<HKWorkoutActivityType> = [
        .running, .cycling, .swimming, .rowing, .elliptical, .walking, .hiking, .stairClimbing,
        .stairs, .highIntensityIntervalTraining, .jumpRope, .mixedCardio, .crossCountrySkiing,
        .cardioDance, .stepTraining, .handCycling, .wheelchairRunPace, .wheelchairWalkPace,
        .swimBikeRun, .kickboxing, .boxing, .skatingSports, .paddleSports, .snowSports
    ]

    private init() {}

    /// Health ist nutzbar: Gerät unterstützt es und der Erklärtext steht in der Info.plist.
    var isAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
            && Bundle.main.object(forInfoDictionaryKey: "NSHealthShareUsageDescription") != nil
    }

    /// Fragt einmal nach Lesezugriff auf Trainings und Schritte. Ob jemand das Lesen ablehnt, verrät
    /// Apple aus Datenschutzgründen nicht: Abgelehnt sieht aus wie „keine Daten“.
    func requestAccess() async -> Bool {
        guard isAvailable else { return false }
        let types: Set<HKObjectType> = [HKObjectType.workoutType(), HKQuantityType(.stepCount)]
        do {
            try await store.requestAuthorization(toShare: [], read: types)
            return true
        } catch {
            // z. B. fehlende Capability „HealthKit“ im Xcode-Projekt.
            #if DEBUG
            print("HealthService: Zugriff nicht möglich: \(error)")
            #endif
            return false
        }
    }

    /// Cardio-Einheiten aus Health im Zeitraum, die mindestens `minMinutes` lang sind.
    func cardioSessions(in interval: DateInterval, minMinutes: Int) async -> Int {
        guard isAvailable else { return 0 }
        let predicate = HKQuery.predicateForSamples(withStart: interval.start, end: interval.end)
        let descriptor = HKSampleQueryDescriptor(predicates: [.workout(predicate)], sortDescriptors: [])
        do {
            let workouts = try await descriptor.result(for: store)
            return workouts.filter {
                cardioTypes.contains($0.workoutActivityType) && $0.duration >= Double(minMinutes * 60)
            }.count
        } catch {
            return 0
        }
    }

    /// Minuten aller Cardio-Einheiten aus Health im Zeitraum (für Crew-Challenges).
    func cardioMinutes(in interval: DateInterval) async -> Int {
        guard isAvailable else { return 0 }
        let predicate = HKQuery.predicateForSamples(withStart: interval.start, end: interval.end)
        let descriptor = HKSampleQueryDescriptor(predicates: [.workout(predicate)], sortDescriptors: [])
        do {
            let workouts = try await descriptor.result(for: store)
            let seconds = workouts.filter { cardioTypes.contains($0.workoutActivityType) }.reduce(0) { $0 + $1.duration }
            return Int(seconds / 60)
        } catch {
            return 0
        }
    }

    /// Anzahl Tage im Zeitraum mit mindestens `minSteps` Schritten.
    func daysWithSteps(in interval: DateInterval, minSteps: Int) async -> Int {
        guard isAvailable else { return 0 }
        let predicate = HKQuery.predicateForSamples(withStart: interval.start, end: interval.end)
        let descriptor = HKStatisticsCollectionQueryDescriptor(
            predicate: HKSamplePredicate.quantitySample(type: HKQuantityType(.stepCount), predicate: predicate),
            options: .cumulativeSum,
            anchorDate: interval.start,
            intervalComponents: DateComponents(day: 1)
        )
        do {
            let collection = try await descriptor.result(for: store)
            var days = 0
            collection.enumerateStatistics(from: interval.start, to: interval.end) { statistics, _ in
                let steps = statistics.sumQuantity()?.doubleValue(for: .count()) ?? 0
                if steps >= Double(minSteps) { days += 1 }
            }
            return days
        } catch {
            return 0
        }
    }
}

/// Fortschritt der Quests außerhalb des Trainings für die laufende Woche. Prüft beim Öffnen der App
/// und nach jedem Cardio-Eintrag, ob eine Quest erreicht ist, und speichert sie dann.
@MainActor
@Observable
final class ActivityQuestTracker {
    static let shared = ActivityQuestTracker()

    /// Cardio-Einheiten dieser Woche (Health + eigene Einträge ab `cardioMinutes`).
    private(set) var cardioThisWeek = 0
    /// Tage dieser Woche mit genug Schritten (nur Health).
    private(set) var stepDaysThisWeek = 0

    /// Einmal nach Apple Health gefragt. Danach fragt iOS selbst nicht noch mal.
    var healthAsked: Bool {
        get { UserDefaults.standard.bool(forKey: Self.askedKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.askedKey); askedVersion += 1 }
    }
    private static let askedKey = "healthAsked"
    /// Nur damit Ansichten nach dem Fragen neu zeichnen (UserDefaults ist nicht beobachtbar).
    private var askedVersion = 0

    private var isRefreshing = false

    private init() {}

    var healthAvailable: Bool { HealthService.shared.isAvailable }
    var healthConnected: Bool { _ = askedVersion; return healthAvailable && healthAsked }

    func progress(_ quest: ActivityQuest) -> Int {
        switch quest {
        case .cardio: return min(cardioThisWeek, quest.target)
        case .steps: return min(stepDaysThisWeek, quest.target)
        }
    }

    /// Anfrage ist technisch gescheitert (z. B. Capability „HealthKit“ fehlt im Projekt).
    /// Nicht dasselbe wie „abgelehnt“, das verrät Apple nicht.
    private(set) var healthFailed = false

    func connectHealth() async {
        if await HealthService.shared.requestAccess() {
            healthAsked = true
            healthFailed = false
            StarterStep.health.complete()
        } else {
            healthFailed = true
        }
        await refresh()
    }

    /// Prüft diese und die letzte Woche. Die letzte Woche, weil eine Uhr Daten vom Sonntag
    /// manchmal erst am Montag nach Health überträgt.
    func refresh(now: Date = .now) async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        let calendar = ProgressEngine.makeCalendar()
        guard let thisWeek = calendar.dateInterval(of: .weekOfYear, for: now),
              let lastWeek = calendar.dateInterval(of: .weekOfYear, for: thisWeek.start.addingTimeInterval(-1))
        else { return }

        for week in [lastWeek, thisWeek] {
            let isCurrent = week == thisWeek
            // Zeitraum nur bis jetzt, damit nichts aus der Zukunft zählt.
            let range = DateInterval(start: week.start, end: min(week.end, now))
            let cardio = await cardioCount(in: range)
            let steps = healthConnected
                ? await HealthService.shared.daysWithSteps(in: range, minSteps: ActivityQuest.stepsPerDay)
                : 0
            if isCurrent {
                cardioThisWeek = cardio
                stepDaysThisWeek = steps
            }
            // Gutgeschrieben wird innerhalb der Woche: jetzt oder, für die letzte Woche, kurz vor ihrem Ende.
            let completedAt = min(now, week.end.addingTimeInterval(-1))
            if cardio >= ActivityQuest.cardio.target {
                ActivityStore.shared.complete(ActivityQuest.cardio.rawValue, weekStart: week.start, at: completedAt, xp: ActivityQuest.cardio.xp)
            }
            if steps >= ActivityQuest.steps.target {
                ActivityStore.shared.complete(ActivityQuest.steps.rawValue, weekStart: week.start, at: completedAt, xp: ActivityQuest.steps.xp)
            }
        }
    }

    private func cardioCount(in range: DateInterval) async -> Int {
        let manual = ActivityStore.shared.cardio(in: range)
            .filter { $0.minutes >= ActivityQuest.cardioMinutes }
            .count
        let health = healthConnected
            ? await HealthService.shared.cardioSessions(in: range, minMinutes: ActivityQuest.cardioMinutes)
            : 0
        return manual + health
    }
}
