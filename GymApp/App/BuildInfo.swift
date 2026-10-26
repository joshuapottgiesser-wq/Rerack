import Foundation

/// Zeigt, welcher Code-Stand gerade läuft (Einstellungen, ganz unten).
/// `stamp` setzt `scripts/stamp-build.sh` vor jedem Commit. Nicht von Hand ändern.
enum BuildInfo {
    static let stamp = "26.10.2026, 10:14"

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
