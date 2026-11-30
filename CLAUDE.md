# CLAUDE.md – Projektkontext GymApp („Rerack“)

Übergabe für neue Chats. Stand: 29. Oktober 2026. Antworte auf Deutsch, Joshi möchte „Joshi“ genannt werden.

Diese Datei enthält nur, was jede Session braucht. Ausführliches steht in:
- `docs/ENTSCHEIDUNGEN.md`: festgelegte Entscheidungen, Konzepte, Recherchen, Ideen (XP-System, Comeback, Quests, Community, Feedback, Name/Icon, Code-Review, Strong-Import, Monetarisierung …). **Vor Arbeit an einem dieser Themen den passenden Abschnitt lesen.**
- `docs/VERLAUF.md`: Build-Stände, was wann geändert wurde, was getestet ist und was nicht.
- `README.md`: Funktionsumfang im Detail.

Neue Entscheidungen in `docs/ENTSCHEIDUNGEN.md`, neue Änderungen und Build-Rückmeldungen in `docs/VERLAUF.md` (neueste oben) eintragen. Hier nur Regeln, Konventionen und die offenen Punkte pflegen, Datei unter ca. 150 Zeilen halten.

## Worum es geht

Gamifizierte Fitness-Tracking-App fürs iPhone (SwiftUI + SwiftData, ab iOS 17, Liquid Glass ab iOS 26). Android vielleicht später.
Ziel: Leuten helfen, im Gym dranzubleiben. Seit 02.11.2026 stärker auf erfahrene Lifter ausgerichtet (Joshi baut die App vor allem für sich, Details in `docs/ENTSCHEIDUNGEN.md` → Zielgruppe). Arbeitsname „Rerack“ (seit 27.10.2026), endgültiger Name offen.

**Leitprinzip (nicht als Slogan in der App, sondern als Bauregel):** „Die App, die dich nicht fallen lässt.“
Jedes Feature muss helfen dranzubleiben, Pausen verzeihen statt bestrafen und darf die App nicht überladen.
Features werden bewusst ausgewählt, keine Feature-Sammlung.

## Arbeitsablauf

- Joshi entwickelt am Windows-Laptop. Der Mac dient nur zum Bauen und Testen in Xcode.
- Code liegt auf GitHub: `joshuapottgiesser-wq/Rerack` (öffentlich seit 30.11.2026, vorher privat als `FitnessTracker`). Lokaler Ordner auf Windows: `Documents\Apps\Rerack`.
- Claude arbeitet in einer Cloud-Umgebung, ohne Swift-Compiler. Builds sind deshalb **ungetestet**, das immer dazusagen. Joshi pullt auf dem Mac und meldet Fehler.
- Nach Änderungen: committen (als Joshi, Name und E-Mail wie in `git log`), auf `main` pushen und, wenn sein Rechner verbunden ist, die geänderten Dateien zusätzlich in den Windows-Ordner kopieren.
- Dateien, die nicht ins Repo gehören (Caches wie `__pycache__/`, Build-Ordner, lokale Einstellungen wie `.claude/settings.local.json`), nie committen, sondern **ohne Rückfrage** in die `.gitignore` eintragen und das kurz erwähnen. Vor jedem Commit `git status --untracked-files=all` prüfen, damit nichts liegen bleibt.
- **Code-Stand in der App:** Einstellungen ganz unten zeigen Version (Build), „Code-Stand“ (`GymApp/App/BuildInfo.swift`) und „Gebaut“ (wann Xcode gebaut hat). Vor jedem Commit mit Swift-Änderungen `sh scripts/stamp-build.sh` ausführen und Joshi nach dem Push den Code-Stand nennen, damit er ihn nach dem Neustart vergleichen kann. (Ein automatischer Git-Hook dafür wurde von der Sandbox blockiert.)
- Neue Swift-Dateien im Ordner `GymApp/` erkennt Xcode automatisch (synchronisierter Ordner). Fallback: `project.yml` mit XcodeGen.
- `project.pbxproj` nur ändern, wenn nötig, und Joshi vorher Bescheid geben. Eigene Xcode-Einstellungen (Team, Signing, Capabilities) committet Joshi selbst (Lehre vom 27.10.2026, Pull scheiterte an lokalen Xcode-Änderungen).
- **Server-Überlegungen:** immer CloudKit **und Supabase** vergleichen (Joshi, 01.11.2026). Stand: CloudKit für Feedback, Challenges und Gym-Wand; Supabase, sobald Android, Partner-Gyms oder Prüfungen auf dem Server nötig sind.
- Performance immer in Release bzw. vom Homescreen gestartet beurteilen, nicht mit angehängtem Debugger; messen mit Instruments (Time Profiler, SwiftUI).

## Code-Konventionen

- Texte immer zweisprachig: `L("Deutsch", "English")`. Gespeicherte Übungs- und Muskelnamen sind deutsch und werden mit `Names.show(...)` angezeigt.
- Farben, Schrift und Haptik über `Theme`, `AppFont`, `Haptics` (`GymApp/Design`). Farben kommen aus der aktuellen `AppPalette`: Akzent `Theme.ember`, Schrift darauf `Theme.onAccent`, Daten `Theme.data`, XP `Theme.xp`. Karten mit `.glassCard(...)` (feste Fläche), Glas mit `.liquidGlass(in:)` nur für Knöpfe und Leisten, Hauptbuttons mit `ChunkyButtonStyle`.
- Eingaben begrenzen mit `InputLimits` (0–1000 kg, 1–200 Wdh.).
- Einstellungen über `@AppStorage`: `appLanguage`, `appAppearance`, `appPalette`, `weeklyGoal`, `restSeconds`, `fineWeightSteps`, `hideExerciseDemo`, `userName`, `dashboardWidgets`, `dashboardStrengthExercise`, `weeklyPlan`, `togetherName`, `togetherShowWeights`, `strengthShowSets`.
- Daten bleiben lokal auf dem iPhone (SwiftData), es gibt kein Konto. Das ist Absicht (siehe „Fair & privat“). Ausnahme nur nach aktiver Zustimmung: Crews (iCloud) und Train Together (SharePlay).
- SwiftData immer mit `cloudKitDatabase: .none`. Sonst synchronisiert es automatisch, sobald die App CloudKit nutzt, und die Datenbank öffnet nicht mehr.
- **Datenmodell ändern nur mit neuer Schema-Version** (`GymApp/App/AppDatabase.swift`, Anleitung oben in der Datei): alte Modelle im neuesten Schema einfrieren (wie `SchemaV1`), neues Schema + Migrationsschritt anlegen. Aktuell: `SchemaV2` (seit 28.10.2026). Sonst kann ein Update die Datenbank nicht mehr öffnen.
- Neue Required-Reason-APIs (UserDefaults, Datei-Zeitstempel, Systemlaufzeit, Speicherplatz …) in `GymApp/PrivacyInfo.xcprivacy` eintragen. Sobald Daten das iPhone verlassen (Feedback, Community), dort auch `NSPrivacyCollectedDataTypes` ergänzen.
- Daten außerhalb von SwiftData (bewusst, um Migrationen zu vermeiden): Übungs-Notizen `Application Support/exercise-notes.json` (`ExerciseNoteStore`), Cardio/Quests/Startschritte `Application Support/activity.json` (`ActivityStore`), Partner aus Train Together `Application Support/together.json` (`TogetherStore`), Seiten-Einstellung pro Übung in UserDefaults (`ExerciseSides`). Bei einer späteren Schema-Version prüfen, ob sie ins Datenmodell gehören.
- Nach dem Bearbeiten abgeschlossener Trainings `ProgressCache.invalidate()` aufrufen (leert Engine, Kopien, Rekordlisten).
- XP, Level und Streak werden immer aus dem Verlauf berechnet, nicht gespeichert (`XPLedger.build` in `ProgressEngine.swift`).
- **Strong nennen:** in der App nur sachlich als Import-Hinweis (§ 23 MarkenG), kein Logo, kein Anschein einer Verbindung; im App-Store-Namen, Untertitel und Keywords gar nicht (Richtlinie 2.3.7).
- **Pro-Funktionen** prüfen mit `ProStore.shared.isUnlocked(.feature)` und zeigen die Paywall über `.proPaywall($feature)`. Solange `FeatureFlags.proPaywall` aus ist, ist alles frei. Nie Tracking, Verlauf, Statistik, XP/Comeback, Export oder Community (Crews, Train Together, Challenges; Joshi, 04.11.2026) sperren.
- **Vor dem App-Store-Start:** `FeatureFlags.communityTeaser` auf `false` (blendet die „Bald“-Karte aus, der Tab bleibt wegen Train Together und Crews), Markenrecherche „Rerack“ (US-Marke seit 2016, Klasse 9), Datenschutzerklärung (HealthKit), Privacy-Label.

## Was die App schon kann

Dashboard, Training starten (frei, Vorlagen, Wiederholen), Workout-Übersicht (Übungen hinzufügen, verschieben, eigene Übungen), Lift-Fenster (Sätze, Gewicht eintippen, Schritte je Gerät, Gedrückthalten, Pausentimer mit Live Activity, Rekorde, Technik-Fotos mit Tipps), Abschluss mit XP und Comeback, Statistik, Verlauf mit Ansicht und Bearbeiten, Erfolge, Einstellungen (Hell/Dunkel, Sprache, Wochenziel, Pause, Strong-Import, Code-Stand).
Details stehen in `README.md`.

## Wo was liegt

- XP-System und Comeback: `ProgressEngine.swift` (`XPLedger`, `Comeback`, `QuestPool`), `ComebackDashboard.swift` (Variante C), `WorkoutSummaryView.swift` + `WorkoutFlowView.swift` (Variante D), XP-Vorschau in `LiftView.swift`.
- Wochen-Quests Cardio/Schritte: `Logic/ActivityQuests.swift`, Apple Health (nur lesen): `HealthService` (gleiche Datei).
- Startschritte/Onboarding: `Logic/StarterSteps.swift`, `Features/Onboarding/OnboardingView.swift`, `Design/BadgePopView.swift`.
- Abzeichen: `Logic/BadgeCatalog.swift`, Grafik `Design/BadgeArt.swift`, Kachel und Schmiede-Effekt `Design/BadgeTile.swift` (`ForgingBadgeArt`, `BadgeSeen`), Pop-up im Abschluss `Design/BadgeUnlockView.swift`.
- Datenbank und Migration: `App/AppDatabase.swift` (Anleitung oben in der Datei).
- Crews (CloudKit): `Logic/CrewService.swift`, `Logic/CrewModel.swift`, `App/CrewSceneDelegate.swift`, `Features/Community/Crew*.swift`. Jede Crew ist eine geteilte Zone. Zonen nie automatisch löschen.
- Train Together (SharePlay): `Logic/TogetherService.swift`, `Logic/TogetherPlan.swift`, `Logic/TogetherStore.swift`, `Features/Community/`. Eine fremde Änderung darf nie eine Übung mit erledigten Sätzen oder im offenen Lift-Fenster löschen.
- Kurzbefehl-Umleitung: `Logic/TrainingSession.swift`, `App/RerackIntents.swift`, `Features/Profile/RedirectSetupView.swift`.
- Dashboard: Raster B1, „Training starten“ bzw. „Training fortsetzen“ fest unten über der Tab-Leiste (`safeAreaInset`). Widget-Seite mit Wackel-Modus: Katalog und Anordnung in `Logic/Personalization.swift` (`DashboardWidget`, `DashboardLayout.rows`), Bearbeiten und Galerie in `Features/Dashboard/WidgetEditing.swift`. Satz des Tages: `Logic/DailyPhrase.swift`, Logo als Einstellungen-Knopf: `LogoSettingsButton`, Asset `AppLogo`.
- Eigene Vorlagen und Wochenplan: `Features/Workout/TemplateEditorView.swift`, `TodaySuggestionCard.swift`, `Logic/WeeklyPlan.swift`. Vorlage umbenennen oder löschen immer mit `WeeklyPlan.rename` bzw. `remove`.
- Großansicht jeder Statistik: `Features/Stats/StatDetailView.swift`, Antippen und geteilte Bausteine in `StatComponents.swift` (`statExpandable`).
- Stagnierende Lifts mit Alternativen: Regeln und Varianten-Liste in `Logic/StalledLifts.swift`, Karte und Großansicht in `Features/Stats/StalledLiftsViews.swift`.
- Testszenarien: Einstellungen → Entwicklung → Testszenarien, nur in Debug-Builds. `TestScenarios.swift`, `TestScenariosView.swift`. Ersetzt nur Trainings mit `isDemo`. Ausgelegt auf Wochenziel 3.
- Übungs-Icons (Figuren): `Design/ExerciseFigure.swift`, Pfade in `Design/ExerciseFigureData.swift` (erzeugt, nicht von Hand ändern), Entwurf und Export in `design/uebungs-icons/`.
- Technik-Fotos: `ExerciseGuide.swift`, `ExerciseDemo.swift`, Bilder in `Assets.xcassets/Exercises` (2,1 MB, einklappbar). Joshi überlegt, sie langfristig rauszunehmen; Empfehlung: nach dem TestFlight-Test entscheiden.

## Design

**Skills für jede UI- und Design-Arbeit (Joshis Wunsch, immer nutzen):**
- **ui-ux-pro-max** (MIT, liegt in `.claude/skills/ui-ux-pro-max`, Quelle: github.com/nextlevelbuilder/ui-ux-pro-max-skill). Vor UI-Änderungen passende Regeln suchen, immer mit `--stack swiftui`, z. B. `python3 .claude/skills/ui-ux-pro-max/scripts/search.py "progress ring reduce motion" --stack swiftui` (vom Repo-Ordner aus; `${CLAUDE_PLUGIN_ROOT}` aus der SKILL.md ist hier nicht gesetzt). Vor der Abgabe die Checkliste in `references/pro-rules.md` durchgehen. Kein `--design-system --persist`, die Design-Richtung steht schon fest (siehe unten).
- **frontend-design** (Anthropic, github.com/anthropics/claude-code, `plugins/frontend-design`). Nicht ins Repo kopiert, weil nicht frei lizenziert. In Claude-Code-Sessions über das Plugin laden, falls nicht schon eingebaut. Gilt vor allem für neue Screens und Design-Entwürfe auf dem Canvas.
- **Skills von Emil Kowalski** (MIT, seit 29.10.2026 in `.claude/skills/`, Quelle: github.com/emilkowalski/skills, Stand Commit `a81dbca`, Lizenz in `LICENSE-emilkowalski-skills`). Für Rerack passend: `write-swift` (Swift-Code, Concurrency, Tests), `animate`, `review-animations`, `remove-animations`, `find-animation-opportunities`, `improve-animations`, `apple-design` (für Web geschrieben, Prinzipien übertragbar), `break-ui`, `emil-design-eng`, `animation-vocabulary`. Nur fürs Web bzw. React Native, für die App nicht relevant: `animate-expo`, `ask-sonner`, `mobile-native`, `pick-ui-library`, `animation-performance`, `prototype`. Updates: Repo neu klonen und Ordner ersetzen (das `skills`-CLI erreicht npm aus der Cloud-Umgebung nicht).
- Bei Widerspruch gewinnen die festgelegten Entscheidungen in dieser Datei (Ember × Pulse × Glas × Lab, Dark Mode als Favorit).

- Richtung: **Ember × Pulse × Glas × Lab, reduziert** („Aktuell reduziert“, 02.11.2026, siehe `docs/ENTSCHEIDUNGEN.md`): ein Akzent plus eine Datenfarbe, wählbare Paletten, im Dunkelmodus OLED-Schwarz, Glas nur auf der Bedienebene, 3D-Buttons bleiben. Light und Dark Mode, Dark ist Joshis Favorit.
- Design-Canvas mit allen Screens: [Claude-Artifact, Link in docs/links.local.md]
- Designkatalog (10 ursprüngliche Richtungen): [Claude-Artifact, Link in docs/links.local.md]
- Übungsfotos: free-exercise-db (gemeinfrei). Selbst gezeichnete Strichfiguren hat Joshi abgelehnt.

## Kern-Entscheidungen (Kurzfassung, Details in `docs/ENTSCHEIDUNGEN.md`)

- **Erscheinen zählt mehr als Stärke oder Masse.** Training 100 XP (ab 3 Sätzen, max. 1 volles pro Tag), Satz 5 (max. 25), PR 25 (max. 2), Wochenziel 250, Wochen-Quests 50 + 75 + 50 (Früher Start, 2× Cardio 20 Min., 4 Tage 8.000 Schritte). Level-Kurve `800 + 200 × (Level − 1)`.
- **Comeback statt Reset:** 14 Tage Puffer, danach −1 Level pro 2 Wochen (max. −3, gedeckelt auf 8 Wochen Rückweg), Bestmarke bleibt, Muscle Memory ×2 bis zur Bestmarke. Dashboard Variante C, Abschluss Variante D.
- **Fair & privat:** lokal, kein Konto, Verlauf und Statistik nie gesperrt, kein Analytics-Tracking.
- Serie in Wochen, keine XP für Ruhetage. Abzeichen sollen dauerhaft werden (Option 1, `SchemaV3`, noch nicht gebaut).
- Community: Train Together per SharePlay zuerst (gebaut auf `feature/train-together`, ungetestet, Details in `docs/ENTSCHEIDUNGEN.md`), Crews per `CKShare` (ebenfalls dort gebaut, ungetestet), später offene Challenges über die öffentliche CloudKit-Datenbank, In-App-Feedback über CloudKit.
- Raus: Ghost-Duell (stattdessen PR-Animation), Frühe Beweise, Glutkarte, Fokus per Kurzbefehl (seit 29.10.2026 nur noch die Instagram-Umleitung).

## Offene Punkte

1. **Vor TestFlight testen (wichtigster Punkt):** erster Start mit `SchemaV2` auf Joshis iPhone mit allen Trainings (vorher CSV-Export), ein komplettes Training, XP/Comeback gegen den Strong-Verlauf. Fast alles seit 25.10.2026 ist nur gebaut, nicht im Detail getestet (Liste in `docs/VERLAUF.md`). Noch zu testen (04.11.2026, auf `main`): Rückfrage „Training löschen“ direkt am Knopf; seit 05.11.2026 Heute-Tab ohne Lücken und Widgets per Ziehen verschieben (Prüfen-Punkte in `docs/VERLAUF.md`).
2. **TestFlight-Vorbereitung:** `ITSAppUsesNonExemptEncryption = NO`, Build-Nummer pro Upload erhöhen, Team/Signing, HealthKit-Capability + `NSHealthShareUsageDescription` (Joshi in Xcode, Text-Vorschlag in `docs/ENTSCHEIDUNGEN.md` → Wochen-Quests). **Apple Developer Account ist seit 30.10.2026 da (Joshi).** Damit jetzt möglich: TestFlight, CloudKit (In-App-Feedback, Challenges), SharePlay, HealthKit auf dem Gerät. Freunde sind externe Tester (bis 10.000, erster Build braucht Beta App Review), interne Tester müssen App-Store-Connect-Nutzer im Team sein (bis 100). Builds laufen nach 90 Tagen ab. Bundle-ID `de.joshi.gymapp` ist nach dem ersten Upload fest. **CloudKit-Schema nach Production übertragen** (CloudKit Console → Container `iCloud.de.joshi.gymapp` → Schema → Deploy Schema Changes), sonst funktionieren Crews in TestFlight-/App-Store-Builds nicht. Nach jedem neuen Record-Typ oder Feld wiederholen (zuletzt `CrewMember.liveSince`, 03.11.2026); vorher einmal im Debug-Build auslösen, damit Development das Feld kennt.
3. Q1 Tests für XP/Comeback/Import (braucht einmal Xcode für das Test-Target). Weitere offene Code-Review-Befunde: Q5, Q6, Q8, Q9.
4. Design-Kritik: Dynamic Type (P1), Schnellstart (P3).
5. Seit 03.11.2026 auf `main`: Design „Aktuell reduziert“, Train Together (SharePlay) und Crews (CloudKit). Crew gründen klappt seit 04.11.2026 (Container fehlte bzw. war nicht mit der App-ID verknüpft, siehe `docs/VERLAUF.md`); Einladen und Beitreten mit zwei Geräten noch ungetestet. Vor TestFlight CloudKit-Schema nach Production deployen, sonst scheitern Crews bei allen Testern. Capabilities „Group Activities“ und „iCloud“ mit CloudKit plus `CKSharingSupported` (Details in `docs/VERLAUF.md`).
6. PR-Animation nach dem Training.
7. Performance: Dashboard hinter dem Trainingsfenster zeichnet nach jedem Satz neu (nächster Kandidat); `ProgressCache.prefetch` prüfen; langfristig Laden im Hintergrund (`ModelContext` im Hintergrund, Skeleton statt Ladebildschirm, `xp(for:)` über `persistentModelID`).
8. Nach dem Freundetest: Winter Arc / offizielle Challenges (öffentliche CloudKit-Datenbank), Events mit Abzeichen, In-App-Feedback über CloudKit (+ „CSV importieren“ im Feedback-Dashboard), dauerhafte Abzeichen (`SchemaV3`).
9. Name: Favoriten aus der Namens-Abstimmung (Sammlung `ballots`) per ArtifactData auslesen, dann DPMA/EUIPO prüfen.
10. Später: Kurz-Vorlagen, Duo-Pakt und Wochen-Duell in der Crew, Apple Watch, Pausen-Ton, Makro-Tracker, Tab-Wechsel mit eigener Tab-Leiste (Entscheidung offen).
