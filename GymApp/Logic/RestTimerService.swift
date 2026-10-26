//
//  RestTimerService.swift
//
//  Pausentimer außerhalb der App: Live Activity (Sperrbildschirm, Dynamic Island) und eine
//  Mitteilung am Pausenende. Der Countdown in der App selbst läuft in `LiftView`.
//

import Foundation
import ActivityKit
import UserNotifications

/// Startet, verlängert und beendet die Pausen-Live-Activity und die Mitteilung am Pausenende.
enum RestTimerService {
    private static let notificationID = "rest-timer-end"

    // MARK: Start / Update / Stop

    static func start(workoutTitle: String, exercise: String, end: Date, nextUp: String) {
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
    static func update(end: Date, exercise: String, nextUp: String) {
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
