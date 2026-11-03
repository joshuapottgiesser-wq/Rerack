//
//  GymAppApp.swift
//
//  Einstiegspunkt der App. Öffnet die SwiftData-Datenbank (`AppDatabase`), füllt sie beim allerersten
//  Start mit Übungen, Vorlagen und Beispiel-Trainings (`SeedData`) und zeigt danach `RootView`.
//  Lässt sich die Datenbank nicht öffnen, erscheint `DatabaseErrorView` statt eines Absturzes.
//

import SwiftUI
import SwiftData

@main
struct GymAppApp: App {
    /// Nötig für Crew-Einladungen, siehe `CrewSceneDelegate`.
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    /// Wird einmal beim Start geladen. Früher stand hier `fatalError`, dann wäre die App bei einem
    /// Datenbankfehler bei jedem Start abgestürzt (S1 aus dem Code-Review, behoben am 26.10.2026).
    private let database = AppDatabase.load()

    var body: some Scene {
        WindowGroup {
            switch database {
            case .success(let container):
                RootView()
                    .onAppear {
                        SeedData.seedIfNeeded(container.mainContext)
                    }
                    .modelContainer(container)
            case .failure(let error):
                DatabaseErrorView(error: error)
            }
        }
    }
}

/// Wird gezeigt, wenn die Datenbank nicht geöffnet werden kann. Löscht nichts.
struct DatabaseErrorView: View {
    let error: Error

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Image(systemName: "externaldrive.badge.exclamationmark")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(Theme.ember)
                    Text(L("Deine Daten konnten nicht geladen werden", "Your data couldn't be loaded"))
                        .font(AppFont.title(26))
                        .foregroundStyle(Theme.fg)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(L("Deine Trainings sind nicht gelöscht. Sie liegen weiter auf diesem iPhone. Meist hilft ein Update der App. Bitte schick den Fehlertext unten an den Entwickler.",
                           "Your workouts are not deleted. They are still on this iPhone. Usually an app update fixes this. Please send the error text below to the developer."))
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(String(describing: error))
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(Theme.fg)
                        .textSelection(.enabled)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.track))
                    Text(L("Code-Stand \(BuildInfo.stamp)", "Code version \(BuildInfo.stamp)"))
                        .font(AppFont.label)
                        .foregroundStyle(Theme.muted)
                }
                .padding(24)
            }
        }
    }
}
