//
//  RestTimerService.swift
//
//  Pausentimer außerhalb der App: Live Activity (Sperrbildschirm, Dynamic Island) und eine
//  Mitteilung am Pausenende. Der Countdown in der App selbst läuft in `LiftView`.
//  Ende und Länge der laufenden Pause liegen zusätzlich in UserDefaults (`running`). Vorher hingen sie nur
//  als `@State` im Lift-Fenster. Wurde das Fenster neu aufgebaut (App im Hintergrund von iOS beendet,
//  Training minimiert, Fenster neu geöffnet), war die Pause in der App weg, die Live Activity lief aber
//  weiter (Joshi, 08.11.2026). Jetzt holt sich das Lift-Fenster die Pause beim Erscheinen zurück.
//

import Foundation
import ActivityKit
import UserNotifications

/// Startet, verlängert und beendet die Pausen-Live-Activity und die Mitteilung am Pausenende.
enum RestTimerService {
    private static let notificationID = "rest-timer-end"
    private static let endKey = "restTimerEnd"
    private static let totalKey = "restTimerTotal"

    /// Laufende Pause: Ende und Gesamtlänge (für den Ring). `nil`, wenn keine läuft oder sie schon vorbei ist.
    static var running: (end: Date, total: Double)? {
        let defaults = UserDefaults.standard
        let stamp = defaults.double(forKey: endKey)
        guard stamp > 0 else { return nil }
        let end = Date(timeIntervalSince1970: stamp)
        let left = end.timeIntervalSinceNow
        guard left > 0.5 else { return nil }
        return (end, max(defaults.double(forKey: totalKey), left))
    }

    private static func remember(end: Date, total: Double) {
        let defaults = UserDefaults.standard
        defaults.set(end.timeIntervalSince1970, forKey: endKey)
        defaults.set(total, forKey: totalKey)
    }

    private static func forget() {
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: endKey)
        defaults.removeObject(forKey: totalKey)
    }

    // MARK: Start / Update / Stop

    static func start(workoutTitle: String, exercise: String, end: Date, total: Double, nextUp: String) {
        remember(end: end, total: total)
        scheduleNotification(at: end, exercise: exercise, nextUp: nextUp)

        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let state = RestTimerAttributes.ContentState(startDate: .now, endDate: end, nextUp: nextUp)
        let content = ActivityContent(state: state, staleDate: end.addingTimeInterval(120))
        let attributes = RestTimerAttributes(workoutTitle: workoutTitle, exerciseName: exercise, pauseLabel: L("Pause", "Rest"))

        let running = Activity<RestTimerAttributes>.activities
        Task {
            // Eine laufende Pause der gleichen Übung nur aktualisieren, sonst neu starten.
            if let current = running.first, current.attributes.exerciseName == exercise {
                await current.update(content)
                for extra in running.dropFirst() {
                    await extra.end(nil, dismissalPolicy: .immediate)
                }
                return
            }
            for activity in running {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
            _ = try? Activity.request(attributes: attributes, content: content, pushType: nil)
        }
    }

    /// Pause verlängern oder verkürzen.
    static func update(end: Date, total: Double, exercise: String, nextUp: String) {
        remember(end: end, total: total)
        scheduleNotification(at: end, exercise: exercise, nextUp: nextUp)
        let running = Activity<RestTimerAttributes>.activities
        Task {
            for activity in running {
                let old = activity.content.state
                let state = RestTimerAttributes.ContentState(startDate: old.startDate, endDate: end, nextUp: nextUp)
                await activity.update(ActivityContent(state: state, staleDate: end.addingTimeInterval(120)))
            }
        }
    }

    /// Pause beenden (übersprungen, abgelaufen oder Training fertig).
    static func stop() {
        forget()
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [notificationID])
        let running = Activity<RestTimerAttributes>.activities
        Task {
            for activity in running {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
    }

    // MARK: Mitteilung

    /// Einmal beim ersten Training fragen, ob die App Mitteilungen senden darf.
    static func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private static func scheduleNotification(at end: Date, exercise: String, nextUp: String) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [notificationID])
        let seconds = end.timeIntervalSinceNow
        guard seconds > 1 else { return }

        let content = UNMutableNotificationContent()
        content.title = L("Pause vorbei", "Rest is over")
        content.body = "\(exercise) · \(nextUp)"
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        center.add(UNNotificationRequest(identifier: notificationID, content: content, trigger: trigger))
    }
}
