//
//  RestTimerAttributes.swift
//
//  Gemeinsame Daten von App und Widget-Erweiterung für die Pausen-Live-Activity.
//  Diese Datei gehört zu beiden Targets.
//

import Foundation
import ActivityKit

/// Daten der Pausentimer-Live-Activity. Wird von App und Widget-Erweiterung gemeinsam genutzt.
struct RestTimerAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        /// Beginn der aktuellen Pause.
        var startDate: Date
        /// Ende der aktuellen Pause.
        var endDate: Date
        /// Zum Beispiel „Nächster Satz: 85 kg × 6“.
        var nextUp: String
    }

    var workoutTitle: String
    var exerciseName: String
    /// „Pause“ bzw. „Rest“, je nach App-Sprache.
    var pauseLabel: String
}
