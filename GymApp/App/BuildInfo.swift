//
//  BuildInfo.swift
//
//  Zeigt in den Einstellungen, welcher Code-Stand gerade auf dem iPhone läuft.
//  `stamp` wird von `scripts/stamp-build.sh` vor jedem Commit überschrieben, Version und Build kommen
//  aus dem Xcode-Projekt, `builtAt` aus dem Änderungsdatum der App-Datei.
//

import Foundation

/// Zeigt, welcher Code-Stand gerade läuft (Einstellungen, ganz unten).
/// `stamp` setzt `scripts/stamp-build.sh` vor jedem Commit. Nicht von Hand ändern.
enum BuildInfo {
<<<<<<< Updated upstream
    static let stamp = "05.11.2026, 20:03"
=======
    static let stamp = "05.11.2026, 20:06"
>>>>>>> Stashed changes

    /// Name unter dem App-Icon (INFOPLIST_KEY_CFBundleDisplayName im Xcode-Projekt, Arbeitsname seit
    /// 27.10.2026: „Rerack“). Texte in der App lesen ihn von hier, damit ein neuer Name nur im Projekt geändert wird.
    static var appName: String {
        Bundle.main.infoDictionary?["CFBundleDisplayName"] as? String
            ?? Bundle.main.infoDictionary?["CFBundleName"] as? String
            ?? "App"
    }

    /// Version und Build aus den Projekteinstellungen (MARKETING_VERSION, CURRENT_PROJECT_VERSION).
    static var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
    }

    static var buildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
    }

    /// Wann Xcode die App zuletzt gebaut hat (Änderungsdatum der ausführbaren Datei).
    /// Ändert sich bei jedem neuen Build, auch wenn sich am Code nichts geändert hat.
    static var builtAt: Date? {
        guard let url = Bundle.main.executableURL else { return nil }
        return (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
    }
}
