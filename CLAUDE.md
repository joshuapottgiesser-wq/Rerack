# CLAUDE.md – Projektkontext GymApp

Übergabe für neue Chats. Stand: 26. Oktober 2026. Antworte auf Deutsch, Joshi möchte „Joshi“ genannt werden.

## Worum es geht

Gamifizierte Fitness-Tracking-App fürs iPhone (SwiftUI + SwiftData, ab iOS 17, Liquid Glass ab iOS 26). Android vielleicht später.
Ziel: Leuten helfen, im Gym dranzubleiben. Der Name ist noch ein Platzhalter.

**Leitprinzip (nicht als Slogan in der App, sondern als Bauregel):** „Die App, die dich nicht fallen lässt.“
Jedes Feature muss helfen dranzubleiben, Pausen verzeihen statt bestrafen und darf die App nicht überladen.
Features werden bewusst ausgewählt, keine Feature-Sammlung.

## Arbeitsablauf

- Joshi entwickelt am Windows-Laptop. Der Mac dient nur zum Bauen und Testen in Xcode.
- Code liegt auf GitHub: `joshuapottgiesser-wq/FitnessTracker` (privat). Lokaler Ordner auf Windows: `C:\Users\joshu\Documents\claude\fitnessTracker`.
- Claude arbeitet in einer Cloud-Umgebung, ohne Swift-Compiler. Builds sind deshalb **ungetestet**, das immer dazusagen. Joshi pullt auf dem Mac und meldet Fehler.
- Nach Änderungen: committen (als Joshi, Name und E-Mail wie in `git log`), auf `main` pushen und, wenn sein Rechner verbunden ist, die geänderten Dateien zusätzlich in den Windows-Ordner kopieren.
- Dateien, die nicht ins Repo gehören (Caches wie `__pycache__/`, Build-Ordner, lokale Einstellungen wie `.claude/settings.local.json`), nie committen, sondern **ohne Rückfrage** in die `.gitignore` eintragen und das kurz erwähnen. Vor jedem Commit `git status --untracked-files=all` prüfen, damit nichts liegen bleibt.
- **Code-Stand in der App:** Einstellungen ganz unten zeigen Version (Build), „Code-Stand“ (`GymApp/App/BuildInfo.swift`) und „Gebaut“ (wann Xcode gebaut hat). Vor jedem Commit mit Swift-Änderungen `sh scripts/stamp-build.sh` ausführen und Joshi nach dem Push den Code-Stand nennen, damit er ihn nach dem Neustart vergleichen kann. (Ein automatischer Git-Hook dafür wurde von der Sandbox blockiert.)
- Neue Swift-Dateien im Ordner `GymApp/` erkennt Xcode automatisch (synchronisierter Ordner). Fallback: `project.yml` mit XcodeGen.

## Code-Konventionen

- Texte immer zweisprachig: `L("Deutsch", "English")`. Gespeicherte Übungs- und Muskelnamen sind deutsch und werden mit `Names.show(...)` angezeigt.
- Farben, Schrift und Haptik über `Theme`, `AppFont`, `Haptics` (`GymApp/Design`). Karten mit `.glassCard(...)`, Glas mit `.liquidGlass(in:)`, Hauptbuttons mit `ChunkyButtonStyle`.
- Eingaben begrenzen mit `InputLimits` (0–1000 kg, 1–200 Wdh.).
- Einstellungen über `@AppStorage`: `appLanguage`, `appAppearance`, `weeklyGoal`, `restSeconds`, `fineWeightSteps`, `hideExerciseDemo`.
- Daten bleiben lokal auf dem iPhone (SwiftData), es gibt kein Konto. Das ist Absicht (siehe „Fair & privat“).
- **Datenmodell ändern nur mit neuer Schema-Version** (`GymApp/App/AppDatabase.swift`, Anleitung oben in der Datei): alte Modelle in `SchemaV1` einfrieren, `SchemaV2` + Migrationsschritt anlegen. Sonst kann ein Update die Datenbank nicht mehr öffnen.
- Neue Required-Reason-APIs (UserDefaults, Datei-Zeitstempel, Systemlaufzeit, Speicherplatz …) in `GymApp/PrivacyInfo.xcprivacy` eintragen. Sobald Daten das iPhone verlassen (Feedback, Community), dort auch `NSPrivacyCollectedDataTypes` ergänzen.

## Was die App schon kann

Dashboard, Training starten (frei, Vorlagen, Wiederholen), Workout-Übersicht (Übungen hinzufügen, verschieben, eigene Übungen), Lift-Fenster (Sätze, Gewicht eintippen, Schritte je Gerät, Gedrückthalten, Pausentimer mit Live Activity, Rekorde, Technik-Fotos mit Tipps), Abschluss mit XP und Comeback, Statistik, Verlauf mit Ansicht und Bearbeiten, Erfolge, Einstellungen (Hell/Dunkel, Sprache, Wochenziel, Pause, Strong-Import, Code-Stand).
Details stehen in `README.md`.

**Build-Stand:** Der Stand vom 25.10.2026 baut laut Joshi am 26.10.2026 fehlerfrei. Er umfasst das XP-System mit Comeback C + D, das entschlackte Dashboard, „Training starten“ fest unten, die Testszenarien und die Technik-Fotos (Layout passt laut Joshi). Strong-Import und Dashboard-Raster B1 laufen laut Joshi („funktioniert super“). Im Detail getestet ist das meiste noch nicht (siehe offener Punkt 2).

**Build vom 26.10.2026, Code-Stand 15:16:** baut laut Joshi fehlerfrei, die App startet mit der neuen Datenbank-Versionierung (`SchemaV1`, Einstellungen erreichbar). Kurz geprüft und laut Joshi in Ordnung: schnellerer Abschluss, Pausenende nur mit Vibration, CSV-Export und Wiedereinlesen. Ausführlicher Test im nächsten Training. Der Rest kompiliert, ist aber inhaltlich noch nicht im Detail getestet.

**Vorbereitung TestFlight mit Freunden (Joshi, 27.10.2026):** Jetzt die App für den Test mit Freunden fertig machen. Quests vielleicht erst später, Community kommt als Update. Code-Stand siehe BuildInfo, ungetestet:
- **Keine Beispiel-Trainings mehr** (`SeedData.seedIfNeeded` legt nur Übungen und Vorlagen an, `seedDemoHistory` gelöscht). Grund: `isDemo` wurde nur beim Löschen und Strong-Import beachtet, sonst zählten die Beispiele für XP, Level, Abzeichen, Rekorde, Wochenziel und vorbelegte Gewichte. Bestehende Installationen ändern sich nicht.
- **Startbildschirm** `Features/Onboarding/OnboardingView.swift`: 1. Konzept (Erscheinen zählt, Wochenziel statt Tagesserie, Pausen werden verziehen), 2. Wochenziel 1–7, 3. Strong-Import (`StrongImportView` per NavigationLink). Erscheint über `RootView` (`fullScreenCover`), solange `@AppStorage("onboardingDone")` falsch ist und es keine Trainings gibt; wer schon Trainings hat, wird still als eingeführt markiert. Einstellungen → „Einführung ansehen“ öffnet ihn erneut (zum Testen für Joshi).
- **Leere Zustände:** Dashboard zeigt vor dem ersten Training die Karte „So sammelst du XP“ (Werte aus `XP`), Erfolge einen Erklärsatz. Statistik und Verlauf hatten schon einen.
- **Community-Vorschau (27.10.2026, Joshi):** fünfter Tab „Community“ mit Hinweis „Bald“ (`Features/Community/CommunityTeaserView.swift`): Train Together, Crews, Challenges als reine Beschreibung, keine Knöpfe, Bitte um TestFlight-Feedback. Sichtbar über `FeatureFlags.communityTeaser`. **Vor dem App-Store-Start auf `false` setzen** oder durch die echte Community ersetzen. Entscheidungen Joshi: Train Together kommt in die Community, Challenges unabhängig davon und kostenlos, Challenges sollen ohne App-Update anlegbar sein (öffentliche CloudKit-Datenbank, mittlerer Aufwand). Train Together erst nach dem Freundetest auf eigenem Branch (braucht bezahlten Account, Capability „Group Activities“, `SchemaV2`). Testgeräte: Joshis iPhone + iPad (App ist iPhone-only und läuft dort im Kompatibilitätsmodus; SharePlay über FaceTime/Nachrichten sollte gehen, „iPhones aneinanderhalten“ ist laut Apple nur iPhone, ungeprüft).
- **Noch offen für TestFlight:** `ITSAppUsesNonExemptEncryption = NO` setzen, Build-Nummer pro Upload erhöhen, Team/Signing in Xcode, eigenes Komplett-Training mit dem aktuellen Stand. Startgewichte der Bibliothek gesenkt (27.10.2026): Langhantel = leere Stange (20 kg), Kurzhanteln 4–10 kg, Maschinen und Kabelzug 10–60 kg. Gelten nur ohne Verlauf; die Testszenarien rechnen ebenfalls damit und sind dadurch leichter.
- **Name:** Joshi überlegt „Liftas“ (27.10.2026). Bedenken: klingt fast wie die Gym-Tracker-App „Lyfta“ (laut eigener Seite 7 Mio.+ Nutzer, iOS und Android), englisch als „lift ass“ lesbar, litauisch = Aufzug. Markenrecherche (DPMA/EUIPO) steht aus. Icon soll gemeinsam entstehen, sinnvoll erst nach der Namensentscheidung oder als Symbol ohne Buchstaben. Joshi mochte „Spotter“ (bindet die Community ein), aber mehrfach als Gym-App vergeben; auch „Belay“ ist vergeben („Belay: Strength Tracker“). Idee: „Spotter“ als Name der Community-Funktion. **Namens-Seite mit Abstimmung (27.10.2026):** https://claude.ai/artifact/LCDpQC9yWqswmoqHW3Vwqx, 16 Kandidaten (u. a. Seilschaft, Haltbar, Rerack, Firekeeper, Liftback, Cornerman) plus Liste vergebener Namen. Stimmen in Sammlung `ballots` (ein Dokument pro Person, Feld `votes` = {Namens-ID: rein/vielleicht/raus}), eigene Ideen in `ideas`. Freunde können nur abstimmen, wenn Joshi sie als Bearbeiter einlädt (Personen außerhalb der Organisation haben sonst nur Leserechte). Im nächsten Chat per ArtifactData auslesen, Favoriten dann in DPMA/EUIPO prüfen. **Arbeitsname seit 27.10.2026: „Rerack“** (Joshi). Umgesetzt als Name unter dem Icon (`INFOPLIST_KEY_CFBundleDisplayName` in `project.pbxproj` und `project.yml`); Texte in der App lesen ihn über `BuildInfo.appName` (Einstellungen-Fußzeile, CSV-Dateiname). Interne Namen (Ordner, Target, Schema „GymApp“) und Bundle-ID `de.joshi.gymapp` bleiben, die sieht niemand; die Bundle-ID ist nach dem ersten Upload nach App Store Connect nicht mehr änderbar. **Markenrisiko:** In den USA ist „RERACK“ seit 2016 eingetragen, Klasse 9 (Software für Mobiltelefone), laut Justia live; Inhaber dort nicht sichtbar. Außerdem rerack.com (Dachträger-Händler, kein Fitnessbezug). Für TestFlight mit Freunden unkritisch, vor dem App-Store-Start klären (USPTO-Eintrag prüfen, EUIPO/DPMA). **Icon-Entwürfe (27.10.2026)** auf dem Design-Canvas, Reihe „App-Icon · Arbeitsname Rerack · 6 Entwürfe“: wörtlich Rerack A Ablage (`IconAblage`), B Zurücklegen (`IconZuruecklegen`), C Nur das Rack (`IconHaken`); namensunabhängig bzw. clean D R auf der Stange (`IconMonogramm`), E Glut auf der Stange (`IconGlut`), F Scheibe als Rückweg (`IconScheibe`). Jede Karte: großes Icon, Homescreen hell/dunkel, Wortmarke, kleine Größen; Tweaks `dark` und `name`. Joshi: F okay, aber alles zu Standard. **Runde 2** (Reihe „App-Icon · Runde 2 · eigenständiger“): H Glühende Scheibe (`IconGlutscheibe`, Hantelscheibe als glühende Kohle mit Glutrissen), K Glas-Scheibe (`IconGlasscheibe`, F als Liquid-Glass-Ring), L Flammen-Haken (`IconFlammenhaken`, Flamme formt den J-Haken des Racks, Stangenende liegt darin). Verworfen: Scheibe mit R-Aussparung (sieht aus wie ®), Hantel-Schleife (liest sich als Ω). Joshi: H und K cool, mehr davon. **Runde 3** (Reihe „App-Icon · Runde 3 · Glut und Glas“): H2 Glühender Rand (`IconGlutRand`), H3 Glut steigt (`IconGlutSteigt`, Scheibe füllt sich von unten mit Glut), K2 Glas-Scheibe pur (`IconGlasPur`, ohne Pfeil, mit Griffmulden), K4 Zwei Scheiben (`IconZweiScheiben`, hinten glühend, vorne Glas). Verworfen: Risse nach oben (wirkt wie Käfer), Glas mit Glutrissen (wirkt wie gesprungene Scheibe). **Gewählt: K2 Glas-Scheibe pur (Joshi, 27.10.2026).** Für kleine Größen kräftigere Kanten, Griffmulden umrandet. Eingebaut in `AppIcon.appiconset`: `AppIcon.png` (Standard), `AppIcon-Dark.png`, `AppIcon-Tinted.png` (Graustufen), je 1024 × 1024, RGB ohne Alpha. Quellen und Erzeugung in `design/icon/`. Ungeprüft in Xcode; ab iOS 26 wäre ein Ebenen-Icon mit Icon Composer möglich, nicht nötig.

**Build vom 27.10.2026, Code-Stand 08:55:** läuft laut Joshi, neues App-Icon (K2) und Name „Rerack“ auf dem Homescreen. Vorher scheiterte der Pull an lokalen Xcode-Änderungen an `project.pbxproj` (Terminal brauchte erst macOS-Zugriff auf den Ordner). Lehre: `project.pbxproj` nur ändern, wenn nötig, und Joshi vorher Bescheid geben; eigene Xcode-Einstellungen (Team, Signing) committet er am besten selbst. Startbildschirm, leere Zustände und Startgewichte noch nicht im Detail geprüft. Nach Joshis Simulator-Test (27.10.2026) im Startbildschirm geändert: Zeile „Von Liftern für Lifter“ über der Begrüßung; „Pausen werden verziehen“ nennt jetzt Muscle Memory; Wochenziel-Hinweise eine Stufe nach oben verschoben (4 = Klassiker, 5 = ambitioniert, 6–7 = sehr viel), kein Push/Pull/Beine mehr als Vorgabe (Joshi hält PPL für keinen guten Split); Schritt 3 heißt „Verlauf mitnehmen?“ statt „Kommst du von Strong?“. **Strong nennen:** in der App nur als sachlicher Hinweis auf die Import-Funktion (Bestimmungshinweis, § 23 MarkenG), kein Logo, nicht als Blickfang, kein Anschein einer Verbindung; im App-Store-Namen, Untertitel und in Keywords gar nicht (Richtlinie 2.3.7). Hevy macht es genauso („Import Strong CSV“). Standard-Vorlagen seit 27.10.2026: Ganzkörper A, Ganzkörper B, Oberkörper, Unterkörper (`SeedData.templates`, englische Namen in `Names`, `TestScenarios` rotiert durch alle vier); gelten nur für neue Installationen. Mehr und bessere Vorlagen sollen später kommen (Joshi). Wochenziel-Hinweise mit Aufbau-Vorschlag: 1 Ganzkörper, 2 Full Body mit Vorlagen A/B, 3 aufteilen und jede Muskelgruppe zweimal, 4 Upper/Lower mit Verweis auf die Vorlagen, 5 Ruhetage einplanen, 6–7 Erholung.

**Funktional noch ungetestet (alles vom 26.10.2026):**
- **Wünsche aus dem Training (26.10.2026, nachmittags):**
  - Übung im laufenden Training entfernen: in der Übersicht immer per Papierkorb (mit erledigten Sätzen nur nach Rückfrage), im Lift-Fenster über das neue „…“-Menü oben rechts. Danach geht es mit der nächsten Übung weiter, bei der letzten zurück zur Übersicht. `LiftView.init` liest nichts mehr von einer gelöschten Start-Übung.
  - Erledigte Sätze antippen (oder lange drücken → „Satz bearbeiten“) öffnet `SetEditSheet`: Gewicht und Wiederholungen korrigieren, Rekorde des Trainings werden neu gesetzt, der Pausentimer läuft weiter.
  - Laufendes Training ist jetzt ein großes Sheet statt Vollbild (`RootView`): Nach unten wischen minimiert es. Auf dem Abschluss-Bildschirm ist Wischen gesperrt. **Wischen ruckelte** (Joshi, 26.10.2026): `GlowBackground` nutzt jetzt Farbverläufe (`GlowSpot`) statt drei Kreisen mit `.blur(70–80)`, die bei jeder Bewegung im Fenster und im Dashboard dahinter neu gerechnet wurden. Ungeprüft, ob das reicht. Falls nicht: Glas auf Inhaltskarten (Design-Kritik P3) ist der nächste Verdächtige. Ruckeln ohne angehängtes Xcode prüfen (App vom Homescreen starten), Debug-Builds mit Debugger sind langsamer.
  - Nach Minimieren im Lift-Fenster öffnet „Training fortsetzen“ wieder dieselbe Übung (`WorkoutCoordinator.resumeItem`, gesetzt in `LiftView` bei `onAppear` und `switchTo`, gelöscht, sobald der Pfad leer ist). Die Rekordliste des Verlaufs (`HistoryBookCache`) liegt jetzt in `ProgressCache.liftHistory(for:)` und wird pro Training nur einmal gelesen statt bei jedem Öffnen des Lift-Fensters; `invalidate()` leert sie. Bekannte Grenze: Ein verstelltes, aber noch nicht abgehaktes Gewicht geht beim Minimieren verloren.
  - Statistik: Zeitraum „Alle“ (seit der Woche des ersten Trainings, `ProgressEngine.weeksSinceFirstWorkout`) für Volumen und Kraftkurve. Ab mehr als 12 Wochen zeigt die Zeitachse Monat und Jahr.
  - Übungsauswahl: Haken statt „Fertig“ oben rechts. **Ein Kreuz war im Code nicht zu finden**, falls es noch auftaucht: Screenshot.
- **Aus Joshis Gym-Test (26.10.2026):**
  - „Pause vorbei!“-Vollbild (`RestDoneOverlay`) komplett entfernt. Am Pausenende in der App nur Vibration, die Pausen-Karte verschwindet. Live Activity und Mitteilung bleiben.
  - „Training abschließen“ lädt lange: `ProgressCache` merkt sich jetzt die Kopie jedes abgeschlossenen Trainings (`snapshots`, nach `persistentModelID`). Beim Abschluss wird nur das neue Training gelesen, und das Ergebnis landet direkt im Zwischenspeicher fürs Dashboard (vorher: ganzer Verlauf neu gelesen, danach durch `invalidate()` gleich noch einmal). `invalidate()` leert auch die Kopien, deshalb nach jedem Bearbeiten abgeschlossener Trainings weiter aufrufen. Debug-Ausgabe „Kopien holen“ zeigt die Lesezeit.
- **Befunde aus dem Code-Review umgesetzt (Code-Stand siehe BuildInfo):**
  - S1: `AppDatabase` lädt die Datenbank mit `SchemaV1` + `GymMigrationPlan`. Bei Fehler `DatabaseErrorView` statt Absturz. **Erster Start nach dem Update ist der wichtigste Test:** Öffnet die App normal und sind alle Trainings da, passt die Versionierung zum bestehenden Speicher.
  - S2: `GymApp/PrivacyInfo.xcprivacy` (UserDefaults CA92.1, Datei-Zeitstempel DDA9.1). In Xcode prüfen, dass die Datei im Target „GymApp“ unter „Copy Bundle Resources“ landet.
  - S6: CSV-Export in den Einstellungen (`CSVExport.swift`), Strong-Format + Spalten `Muscle`/`Equipment`, Formel-Injection-Schutz. Wiedereinlesen über den Strong-Import, Sicherungen bekommen die Markierung `backup` und werden von „Strong-Import entfernen“ nicht gelöscht.
  - Q2: Abzeichen „4 Wochen Streak“ nutzt `longestStreakWeeks`. Q3: Statistik zeigt „−X kg“ bzw. „stabil“ wie das Dashboard. Q4: `Names.stored` speichert englisch angezeigte Standardnamen wieder deutsch. Q7: `RecordBook` rundet Gewichte auf 0,25 kg.
- **Strong-Import begrenzt (S3, 26.10.2026):** Dateien über 20 MB werden abgelehnt (nur 20 MB + 1 Byte werden gelesen, `StrongImport.maxFileBytes`), Übungs- und Trainingsnamen auf 40 Zeichen gekürzt (`maxNameLength`).
- **Code-Review:** nur Kommentare, entfernter toter Code und `#if DEBUG` um `TestScenarios.swift`. Sollte sich ohne Verhaltensänderung bauen lassen.
- **Strong-Import entfernen:** Einstellungen → Daten → „Strong-Import entfernen“ (nur sichtbar, wenn es markierte Trainings gibt), mit Rückfrage. Neues optionales Feld `importSource` an `Workout` und `Exercise`. `StrongImport.removeImported` löscht markierte Trainings und nur die importierten Übungen, die in keinem Training und keiner Vorlage mehr vorkommen, danach Rekorde neu. Trainings aus Joshis erstem Import sind noch nicht markiert: Strong-Datei einmal erneut importieren, dann werden die Doppelten nachträglich markiert (nichts wird doppelt angelegt).
- **Performance mit vielen Trainings:** Messung (336 Trainings): erst 537 ms, nach dem Umbau 507,6 ms, davon 489 ms Daten lesen, Rechnen nur ~18 ms. Umbau: `WorkoutSnapshot` (jedes Training einmal aus SwiftData lesen), `ProgressEngine` gruppiert nach Woche (`byWeek`), `ProgressCache.shared.engine(...)` teilt eine Engine zwischen Dashboard, Statistik, Erfolge und Abschluss (neu gerechnet nur bei geänderter Trainingsliste, Wochenziel, Tag oder `invalidate()` nach `WorkoutEditView`, bewusst nicht bei jedem Speichern), `HistoryBookCache` im Lift-Fenster. Statistik danach laut Joshi „erheblich besser“. **Noch offen:** `ProgressCache.prefetch` (Vorladen über `relationshipKeyPathsForPrefetching`, Debug-Ausgabe „Vorladen“). Hilft das nicht, wieder entfernen und offenen Punkt 10 angehen. Debug-Builds schreiben `⏱ ProgressEngine: … ms (davon Daten lesen X ms)` in die Konsole, wenn es länger als 4 ms dauert.
- **Lift-Fenster reagiert besser:** `RepeatStepButton` ist ein echter `Button` mit `RepeatStepButtonStyle` (vorher `DragGesture`, die mit dem Scrollen konkurrierte). Haptik beim Berühren, Schritt beim Loslassen, Gedrückthalten zählt nach 450 ms weiter, Knöpfe über die volle Kartenbreite.
- **Reaktion und Übergänge:** `ChunkyButtonStyle` gibt Haptik beim Berühren, ganze Fläche antippbar. Training öffnet sofort über `onDismiss` (`WorkoutCoordinator.begin/presentPending`) statt nach 0,35 s. „…“-Menü als 44-pt-Kreis. `TabEntrance`: Tab-Wechsel blendet in 0,22 s ein und gleitet 8 pt hoch, mit „Bewegung reduzieren“ nur Einblenden.

**Wo was liegt (zum Nachschlagen):**
- XP-System und Comeback: `ProgressEngine.swift` (`XPLedger`, `Comeback`, `QuestPool`), `ComebackDashboard.swift` (Variante C), `WorkoutSummaryView.swift` + `WorkoutFlowView.swift` (Variante D), XP-Vorschau in `LiftView.swift`.
- Dashboard: Raster B1 (siehe unten), „Training starten“ bzw. „Training fortsetzen“ fest unten über der Tab-Leiste (`safeAreaInset`). Die Volumenkurve steht nur im Statistik-Tab.
- Testszenarien: Einstellungen → Entwicklung → Testszenarien, nur in Debug-Builds. `TestScenarios.swift`, `TestScenariosView.swift`. Ersetzt nur Trainings mit `isDemo`. Ausgelegt auf Wochenziel 3.
- Technik-Fotos: `ExerciseGuide.swift`, `ExerciseDemo.swift`, Bilder in `Assets.xcassets/Exercises` (2,1 MB, einklappbar). Joshi überlegt, sie langfristig rauszunehmen; Empfehlung: nach dem TestFlight-Test entscheiden.

## Design

**Skills für jede UI- und Design-Arbeit (Joshis Wunsch, immer nutzen):**
- **ui-ux-pro-max** (MIT, liegt in `.claude/skills/ui-ux-pro-max`, Quelle: github.com/nextlevelbuilder/ui-ux-pro-max-skill). Vor UI-Änderungen passende Regeln suchen, immer mit `--stack swiftui`, z. B. `python3 .claude/skills/ui-ux-pro-max/scripts/search.py "progress ring reduce motion" --stack swiftui` (vom Repo-Ordner aus; `${CLAUDE_PLUGIN_ROOT}` aus der SKILL.md ist hier nicht gesetzt). Vor der Abgabe die Checkliste in `references/pro-rules.md` durchgehen. Kein `--design-system --persist`, die Design-Richtung steht schon fest (siehe unten).
- **frontend-design** (Anthropic, github.com/anthropics/claude-code, `plugins/frontend-design`). Nicht ins Repo kopiert, weil nicht frei lizenziert. In Claude-Code-Sessions über das Plugin laden, falls nicht schon eingebaut. Gilt vor allem für neue Screens und Design-Entwürfe auf dem Canvas.
- Bei Widerspruch gewinnen die festgelegten Entscheidungen in dieser Datei (Ember × Pulse × Glas × Lab, Dark Mode als Favorit).

- Richtung: **Ember × Pulse × Glas × Lab**. Ember für Streak, XP und Quests, Pulse für das Layout mit 3D-Buttons, Glas für den Liquid-Glass-Look, Lab für die Statistik. Light und Dark Mode, Dark ist Joshis Favorit.
- Design-Canvas mit allen Screens: https://claude.ai/artifact/XBMocLq9iC2ZraomgnYNLh
- Designkatalog (10 ursprüngliche Richtungen): https://claude.ai/artifact/1nKGymNCdttgrBC2h7edmi
- Übungsfotos: free-exercise-db (gemeinfrei). Selbst gezeichnete Strichfiguren hat Joshi abgelehnt.

## USP-Entscheidungen

Konzeptseite mit Joshis Bewertungen: https://claude.ai/artifact/StDb8NgMqmosAaY8iHBH5X

| Konzept | Entscheidung | Notiz |
|---|---|---|
| Comeback statt Reset + Muscle Memory | **Rein** | Nach längerer Pause sinkt das Level, danach doppelte XP, bis man in etwa 2 Wochen wieder auf dem alten Stand ist. Darf sich nicht wie eine Strafe anfühlen. |
| Fair & privat | **Rein** | Lokal, kein Konto, Verlauf und Statistik nie gesperrt, CSV-Export ergänzen |
| Duo-Pakt | **Rein, später** | Teil der Crew. Umsetzung voraussichtlich über iCloud/CloudKit (keine Serverkosten, nur iPhone) |
| Plan B (25 Min.) | Vielleicht | Kein eigener Schalter, lieber fertige Kurz-Vorlagen |
| 66-Tage-Saison | Vielleicht | Lieber als Events mit Abzeichen und Preisen, z. B. eine Winter-Arc-Challenge |
| Fester Gym-Termin | Vielleicht | Nur wenn die App nicht überladen wirkt |
| Ghost-Duell | Raus | Stattdessen: PR-Animation nach dem Training, für das Erfolgsgefühl |
| Frühe Beweise | Raus | Fortschritt gehört eher allgemein aufs Dashboard |
| Glutkarte, Ankommen = Start | Raus | Ankommen = Start wirkt zu invasiv |
| Analytics / Nutzungs-Tracking | Raus (vorerst) | Entschieden am 25.10.2026: kein Tracking in der Testphase, großes App-Tracking widerspricht „Fair & privat“. Joshi interessiert vor allem, welche Funktionen genutzt werden. Für die Testphase: Freunde fragen + TestFlight-Feedback, alles im **Feedback-Dashboard** sammeln: https://claude.ai/artifact/C3cG7bQQ4MDPB4ANMFTHMN (nur Joshi und Bearbeiter lesen/schreiben; Sammlungen `feedback` und `testers` in der Artifact-Datenbank, Claude kann Einträge per ArtifactData ergänzen). Falls später doch: nur Opt-in (standardmäßig aus), z. B. TelemetryDeck (EU-Server, anonymisiert), keine Gewichte, Übungsnamen oder Freitext. |

### Comeback-Design (festgelegt)

Auf dem Canvas in der Reihe „Muscle Memory · eingerostet, nicht verloren“:
- **Dashboard nach einer Pause = Variante C** (`ComebackSchatten`): Ring mit aktuellem Level, Bestmarke als goldener gestrichelter Schatten, 14-Tage-Leiste. Überschrift „Comeback läuft.“, Text: „Keine Sorge, dein Muscle Memory hat nichts vergessen. In zwei Wochen kannst du wieder auf deinem alten Stand sein.“
- **Abschluss = Variante D** (`ComebackXP`): XP-Aufschlüsselung mit „Muscle Memory ×2“, Banner „Level X zurückerobert“.
- A (Glut) und B (Rost) wurden nicht gewählt.

## XP-System (festgelegt am 25.10.2026, in Swift umgesetzt am 25.10.2026, ungetestet)

Umsetzung: `XPLedger.build(...)` in `ProgressEngine.swift` geht alle Trainings chronologisch durch und rechnet XP, Pausen-Abzug, Bestmarke, Muscle Memory und Quests nach. Jedes Training bekommt eine eigene Aufschlüsselung (`WorkoutXP`), die der Abschluss direkt anzeigt.

Grundsatz: Erscheinen zählt mehr als Stärke oder Masse. Ca. 80 % der XP kommen aus Training + Wochenziel. Richtwert: normale Woche mit 3 Trainings ≈ 1.050 XP.

| Quelle | XP | Regel |
|---|---|---|
| Training | 100 | Nur ab mind. 3 erledigten Sätzen. **Max. 1 volles Training pro Tag**, ein zweites am selben Tag gibt nur Satz-XP. |
| Satz | 5 | Max. 25 Sätze pro Training. Viele Sätze sollen sich nicht lohnen (auch schlecht fürs Muskelwachstum). |
| PR | 25 | Max. 2 pro Training. Die eigentliche Belohnung ist die PR-Animation. |
| Wochenziel | 250 | Einmal pro Woche. Für Wochenziel, Streak, Wochen-Punkte im Dashboard und den Comeback-Rückweg zählen nur volle Trainings (ab 3 Sätzen, max. 1 pro Tag). Statistik und Abzeichen zählen weiter alle Trainings. |
| Wochen-Quests | 50–100 | 3 pro Woche, jede zählt einmal. Auswahl wird aus der Kalenderwoche abgeleitet (deterministisch), damit XP weiter aus dem Verlauf berechnet werden können. Der alte Bug (Quest-XP angezeigt, aber nie gutgeschrieben) ist behoben. **Welche Quests es gibt, ist noch offen.** Bis dahin Platzhalter-Pool in `QuestPool.all`: Rekord (50), je 6 Sätze Beine / Rücken / Brust (75). Die frühere Quest „Trainiere X× diese Woche“ ist raus, weil das Wochenziel eigene XP gibt. |
| Events | ca. 500 einmalig | Zeitlich begrenzt (4–6 Wochen, z. B. Winter Arc). Hauptbelohnung ist ein **dauerhaftes Abzeichen**, XP nur am Ende, keine XP zwischendurch. **Soll relativ früh rein.** |

- **Level-Kurve:** vorerst unverändert `800 + 200 × (Level − 1)` XP pro Level.
- **XP werden weiter aus dem Verlauf berechnet**, nicht gespeichert.

### Pausen, Comeback, Muscle Memory
- Die ersten 14 Tage ohne Training kosten nichts (Urlaubs-Puffer).
- Danach −1 Level pro weitere 2 Wochen Pause, maximal −3 Level (bei hohen Leveln weniger, siehe Deckel unten). Umgesetzt mit vollen 14 Tagen: ab 28 Tagen ohne Training −1, ab 42 −2, ab 56 −3. Der Fortschritt innerhalb des Levels bleibt erhalten. Das Level sinkt schon während der Pause, nicht erst beim nächsten Training.
- Die Bestmarke (höchstes Level) bleibt immer gespeichert, das ist der goldene Schatten aus Comeback-Variante C.
- Muscle Memory: doppelte XP, bis die alte Bestmarke wieder erreicht ist. Ausgelegt auf etwa 6 Trainings bzw. 2 Wochen. Kein Zeitlimit, sonst würde man nach langen Pausen bestraft.
- **Achtung, nachgerechnet:** Die 2 Wochen passen bei −1 Level. Bei −2 / −3 Level dauert der Rückweg mit 3 Trainings pro Woche deutlich länger (z. B. Level 14, −3: etwa 15 Trainings ≈ 5 Wochen). Deshalb zeigt das Dashboard den festen Text „In zwei Wochen …“ nur, wenn die Schätzung bei höchstens 2 Wochen liegt, sonst „In etwa N Wochen …“. Statt Resttagen (Canvas: „noch 12 Tage“) zeigt die App geschätzte Rest-Trainings.
- **Deckel (Option B, entschieden und umgesetzt am 25.10.2026):** Eine Pause kostet nie mehr XP, als man mit Muscle Memory in **8 Wochen** zurückholt: `8 × 2 × normale Woche` (normale Woche = Wochenziel × (100 + 15 Sätze × 5) + 250). Wochenziel 2: 9.600 XP, 3: 12.400 XP, 4: 15.200 XP. ×2 bleibt immer gleich. Bis etwa Level 22 greift der Deckel nicht, darüber verliert man weniger Level (Wochenziel 3, 8+ Wochen Pause: Level 25 → −2, Level 40 → −1). Nachgerechnet für Level 2–79 und Wochenziel 1–7: höchstens 8,0 Wochen, wenn man das Wochenziel schafft. Wer seltener trainiert, braucht länger. Code: `Comeback.maxXPLoss(weeklyGoal:)`.
- Beispiele (Wochenziel 3, 15 Sätze, ohne Quests): Level 10 → −1: ≈ 1 Woche, −3: ≈ 3,4 Wochen. Level 20 → −3: ≈ 6,5 Wochen. Level 30 → −2: ≈ 6 Wochen.

### Ruhetage
Keine XP direkt für Ruhetage, sonst bekommt man XP fürs Nichtstun. Stattdessen:
1. Die Serie zählt in Wochen, nicht in Tagen. Ruhetage können nichts kaputtmachen (ist schon so gebaut).
2. Ruhetag positiv anzeigen: Ist man beim Wochenziel im Plan, zeigt das Dashboard an trainingsfreien Tagen z. B. „Ruhetag. Deine Muskeln wachsen jetzt.“
3. Max. 1 volles Training pro Tag (siehe Tabelle).
4. Optionale Quest „Gut erholt“: Muskelgruppe erst nach mind. einem Tag Pause wieder trainieren.

### In-App-Feedback (festgelegt am 25.10.2026, noch nicht gebaut)

Nutzer sollen selbst Feedback geben können, **ohne Mail** (Mail-Lösung hat Joshi abgelehnt). Umsetzung über **CloudKit**, sobald der Apple Developer Account da ist (kommt laut Joshi in den nächsten Tagen).
- **Speicher:** öffentliche CloudKit-Datenbank im Container der App. Kein Drittanbieter, kein eigener Server, keine API-Schlüssel in der App. Schreiben geht nur mit iCloud-Anmeldung am iPhone (von Apple bestätigt). Ohne Anmeldung: klarer Hinweis statt stillem Fehler. Supabase wurde verworfen (Gratis-Projekte pausieren nach 7 Tagen Inaktivität, Drittanbieter, öffentlicher Schlüssel in der App).
- **Einstieg:** „Feedback geben“ in den Einstellungen. In der Testphase optional ein einmaliger, wegklickbarer Hinweis im Abschluss nach dem 5. Training (noch nicht entschieden).
- **Formular (ein Screen):** Typ (Fehler, Idee, Verwirrend, Lob), Bereich (optional, gleiche Liste wie im Feedback-Dashboard), Freitext. Die Leitfragen aus dem Dashboard stehen als antippbare Chips über dem Textfeld und setzen die Frage als Einstieg ein (optional). Darunter sichtbar, was mitgeschickt wird: App-Version, Build, iOS-Version, iPhone-Modell (abschaltbar). **Nie** Trainingsdaten, Gewichte, Verlauf oder eine Nutzer-ID. Button „Feedback senden“, danach Bestätigung in der App.
- **Datensatz (CloudKit-Typ `Feedback`):** `kind`, `area`, `text`, `appVersion`, `build`, `osVersion`, `device`, `phase` (test/live), `createdAt`. Felder passend zum Feedback-Dashboard benennen, damit der Import 1:1 geht.
- **Ins Dashboard:** Eine Admin-Ansicht in der App, nur in Joshis eigenen Builds sichtbar (z. B. per Build-Konfiguration), liest alle Feedback-Datensätze und exportiert sie als CSV. Das Feedback-Dashboard bekommt dafür „CSV importieren“ (Datei-Upload, Duplikate über die CloudKit-Record-ID erkennen). Direkt verbinden geht nicht, das Dashboard darf keine fremden Server abfragen.
- **Voraussetzungen in Xcode (Joshi):** Team mit bezahltem Account wählen, Capability „iCloud“ mit CloudKit hinzufügen, Container anlegen. Danach im CloudKit Dashboard den Typ `Feedback` anlegen und Schreibrechte für angemeldete Nutzer, Leserechte nur für den Entwickler setzen. Vor dem App-Store-Start: Schema in Production deployen, Datenschutzerklärung und App-Datenschutzlabel ergänzen.
- **Bauen:** Code so schreiben, dass der Feedback-Punkt nur erscheint, wenn CloudKit verfügbar ist. Wie immer ungetestet, bis Joshi auf dem Mac baut.

### Design-Kritik Dashboard (25.10.2026, `/impeccable critique`)

Snapshot: `.impeccable/critique/2026-10-25T21-51-52Z__gymapp-features-dashboard-dashboardview-swift.md`. Score 23/36 (Acceptable), nur Code-Review, kein Simulator. Entscheidungen von Joshi: Volumen ins Statistik-Tab, zuerst „Startscreen entschlacken“, alle Punkte notieren.
- [P1] Startscreen entschlacken: erledigt (25.10.2026), baut.
- [P1] **Dynamic Type fehlt:** 165 feste Schriftgrößen. `AppFont` auf Textstile umstellen (`relativeTo:`), Zahlen und Ringe mit `@ScaledMetric`, bei Accessibility-Größen Karten untereinander. 11-pt-Untergrenze (Wochentags-Buchstaben im Dashboard schon auf 11 pt). Weiß auf Orange im Hauptbutton hat im Dark Mode nur 2,9:1 Kontrast. Befehl: `/impeccable typeset`, dann `/impeccable adapt`.
- [P2] **Ruhetag-Zustand** fehlt: an trainingsfreien Tagen „Ruhetag. Deine Muskeln wachsen jetzt.“, wenn man im Plan ist (siehe auch offener Punkt 3). Befehl: `/impeccable clarify`.
- [P2] Quest-Fortschritt statt Checkboxen: erledigt mit B1 (26.10.2026).
- [P3] Liquid Glass liegt auf allen Inhaltskarten. Apple sieht Glas für die Bedienebene vor (Leisten, Buttons), nicht für Inhalt. Prüfen, ob Inhaltskarten auf iOS 26 lieber eine feste Fläche bekommen.
- [P3] Schnellstart: Lange-Drücken auf „Training starten“ für „Letztes Training wiederholen“; später Widget oder App-Kurzbefehl.
- [P3] Leerer Zustand ohne Beispieldaten erklärt nichts (Level, Quests): erledigt am 27.10.2026 mit Startbildschirm und XP-Karte (ungetestet).

### Dashboard-Raster (entschieden am 26.10.2026: **B1 · Kraft und Rekorde**, umgesetzt, läuft laut Joshi)

Joshi will unterschiedlich große Kacheln, teils Quadrate, statt gleich großer Karten. Entwürfe auf dem Design-Canvas:
- Reihe „Dashboard-Raster · 4 Varianten zur Auswahl“: A Held + zwei Quadrate, **B Bento in drei Spalten** (Woche als großes 2×2-Quadrat, Streak und Level als kleine Quadrate, Volumen und Quests breit), C Quests hochkant, D alles auf einen Blick. **Joshi findet B sehr clean.**
- Reihe „Raster B · andere Kennzahlen“: B1 Kraft und Rekorde (Streak, Rekorde, Kraftkurve), B2 Fleiß diese Woche (Sätze, Stunden, Muskelbalance), B3 Rückblick (Level, Ø Trainings/Woche, letztes Training). Claudes Empfehlung: B3 (passt zu „Erscheinen zählt mehr als Masse“); B2 doppelt sich mit den Bein-Quests, B1 belohnt Leistung.
- **Umgesetzt (26.10.2026):** Joshi hat B1 gewählt (gegen Claudes Empfehlung B3, bewusst für Leistungsfeedback). Kopf, Überschrift, `BentoLayout` (großes Wochen-Quadrat + Streak + Rekorde diese Woche), breite Kraftkurve (geschätztes Maximum der häufigsten Übung, 8 Wochen, neutral formuliert: „+X kg“, „Stabil“ oder „−X kg“), Quests mit Fortschritt. Im Comeback ersetzt die Comeback-Ansicht Überschrift und Raster, Kraftkurve und Quests bleiben.

### Strong-Import (26.10.2026, für alle Nutzer, umgesetzt, läuft laut Joshi)

Joshi will, dass Wechsler aus Strong ihren Verlauf mitnehmen können. Gebaut gegen Joshis echten Export (Datei nicht im Repo).
- **Format (echt geprüft):** CSV, Komma, eine Zeile pro Satz. Spaltennamen hängen von der Strong-Sprache ab: deutsch `Datum,Workout-Name,Dauer,Name der Übung,Reihenfolge festlegen,Gewicht,Wiederh.,Entfernung,Sekunden,RPE`, englisch `Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,…`. Bei anderen Sprachen gilt die feste Reihenfolge der ersten 7 Spalten. Datum `yyyy-MM-dd HH:mm:ss`, Dauer `1h 8min`/`47min`/`4.320h 7min`. Satztypen `W` (Aufwärmen, wird übersprungen), `D`, `F`, Zahlen. Keine Einheit in der Datei, deshalb kg/lbs-Auswahl.
- **Unplausible Dauer** (> 4 h, in Strong nicht beendete Trainings, bei Joshi 45 von 336): geschätzt mit 4 min pro Satz, 20–120 min.
- **Übungen:** 27 gängige Strong-Namen werden auf die App-Bibliothek gemappt (z. B. „Bench Press (Barbell)“ → „Bankdrücken“). Alle anderen werden eigene Übungen, Muskelgruppe und Gerät aus dem Namen geschätzt (Regeln in `StrongImport.muscleRules`, Reihenfolge wichtig, gegen alle 106 Übungen aus Joshis Export geprüft, keine landet bei „Sonstiges“).
- **Doppelte:** gleicher Start (Sekunde) + gleicher Name wird übersprungen, ein zweiter Import ist also sicher. Beispieldaten können beim Import entfernt werden (Schalter, Standard an).
- Danach `RecordRecalculator.recompute`, XP/Level/Streak kommen automatisch aus dem Verlauf. Nachgerechnet für Joshis Export: etwa Level 24 (ohne Quests), 9 Pausen mit Comeback.
- **Offen/prüfen:** Performance auf dem iPhone mit vielen Trainings (Wochen-Gruppierung und Messung eingebaut, siehe „Ungetestet“), Muskelgruppe eigener Übungen lässt sich in der App noch nicht ändern.

### Weekly Challenges und Community (Vorschläge vom 26.10.2026, Abstimmung offen)

Seite „Quests und Crew“ mit Abstimmung (Rein / Vielleicht / Raus) pro Punkt: https://claude.ai/artifact/6ZkLQ9tnhsAZqW6B4YmoTG. Joshis Stimmen liegen in der Artifact-Datenbank, Sammlung `votes` (Dokument-ID = Quest- bzw. Baustein-ID, Feld `vote`). **Im nächsten Chat per ArtifactData auslesen**, bevor Quests gebaut werden. Winter Arc kommt erst danach (Joshi, 26.10.2026).
- **Vorschlag Quests:** 3 feste Plätze pro Woche statt Zufall aus einem Topf: Rhythmus (Früher Start, Gut erholt, Erster Schritt im Comeback, Bonus-Training), Körper (6 Sätze je Gruppe, Schwachstelle, Ganzkörper, Zug gleicht Druck, Rumpf), Abwechslung (Neuer Rekord, Plus eins, Neue Übung, Plan durchziehen, Fokus-Training). Später: Cardio-Woche, Zusammen trainiert. Regeln: deterministisch aus Kalenderwoche + Verlauf vor der Woche, nur machbare Quests, keine Ketten, keine Wiederholung in Folge.
- **Nachgerechnet:** Mit 3 × 75 Quest-XP kommen 74 % (nicht 80 %) aus Training + Wochenziel. Vorschlag 50 + 75 + 50 → 78 %.
- **Code-Hinweis:** `QuestPool.Definition.progress` bekommt nur `WeekProgress`. Schwachstelle, Plus eins, Neue Übung und Gut erholt brauchen den Verlauf vor der Woche bzw. Sätze pro Tag → Umbau im `XPLedger`.
- **Community-Konzept:** Crew aus 2–6 Freunden per Einladung, kein öffentlicher Feed. Vergleiche nur relativ zum eigenen Wochenziel, Pause ist kein Versagen, Gewichte nur im Opt-in-Kraft-Duell. Crew-Erfolge geben Abzeichen statt XP (XP bleiben lokal berechenbar). Technik: CloudKit-Freigabe (`CKShare`), nur Apple-Geräte, nicht live. Train Together live im selben Gym über `MultipeerConnectivity` (Prototyp nötig). Apple-Richtlinie 1.2 (Melden, Blockieren) beachten.
- **Joshis Wünsche (26.10.2026) und Machbarkeit (recherchiert am 26.10.2026):**
  - Influencer laden in Communities ein und veranstalten Challenges, dasselbe auch für Freundesgruppen. Freundesgruppen: gut machbar mit `CKShare` (laut Apple-Doku, im Forum zitiert, max. 100 Teilnehmer pro Freigabe). Große Influencer-Communities: nicht sauber ohne eigenen Server (kein Prüfen von Ergebnissen, Schummeln trivial, Moderationspflicht nach Richtlinie 1.2, DSGVO, kein Android mit CloudKit). Vorschlag für den Anfang: kuratierte Challenges, die nur Joshi anlegt (öffentliche CloudKit-Datenbank, nur Entwickler schreibt), Influencer verbreiten den Code, Ranglisten nur innerhalb der eigenen Crew.
  - Lift Together mit verknüpftem Workout: machbar. Statt `MultipeerConnectivity` besser **SharePlay** (`GroupActivities`, `GroupSessionMessenger`): ab iOS 17 auch vor Ort per AirDrop (iPhones aneinanderhalten), sonst über FaceTime oder Nachrichten. Test braucht zwei echte iPhones.
  - Spotify/SoundCloud verknüpfen: Steuern oder Synchronisieren praktisch nicht möglich. Spotify-Entwicklermodus seit 09.03.2026 max. 5 Nutzer, Besitzer braucht Premium; Extended Access nur für eingetragene Firmen mit mind. 250.000 aktiven Nutzern im Monat. SoundCloud-API-Schlüssel nur mit Artist-Pro-Abo. Machbar ohne API: Playlist-Link (Spotify, SoundCloud, Apple Music) am Workout oder an der Crew, öffnet die jeweilige App; Spotify-Jam-Link teilen. Apple Music synchron über MusicKit + SharePlay wäre möglich, braucht aber bei allen ein Apple-Music-Abo.
  - Diese Wünsche stehen seit 27.10.2026 zur Abstimmung auf der Seite „Quests und Crew“ (Tab Community, Block „Deine Wünsche vom 26.10.“, Dokument-IDs `x-…`, z. B. `x-curated`, `x-lift-together`, `x-playlist`). Train-Together-Texte dort auf SharePlay umgestellt.
- **Community-Konzept vom 27.10.2026 (Joshis Denkanstoß, Doc):** https://claude.ai/artifact/RBio3Q4KFbUX2wkrgCTWVP. Joshi: Train Together hat Vorrang (Übungen synchron, Training des anderen sehen), Crews unter Freunden mit Challenges, Influencer-Communities fürs Marketing; Musik zusammen hören hält er selbst für schwierig. Claudes Empfehlung im Doc: Train Together per SharePlay „lokal zuerst“ (jeder trackt eigene Sätze, nur Plan/Status synchron, Gewichte nur per Opt-in), Musik nicht einbauen, statt Influencer-Communities offene Challenges, die nur Joshi anlegt (mit Influencer-Name, Kampagnen-Links `ct=`, Crew mit Freunden pro Challenge), Crews per `CKShare` mit Vorlagen-Challenges. Reihenfolge: Freundetest → Train Together MVP → Events + offizielle Challenges → Crews → Partner-Challenges → später Server/Android. Offene Fragen an Joshi stehen im Doc. Stimmen auf der „Quests und Crew“-Seite: Sammlung `votes` war am 27.10.2026 leer.
- **Entwürfe auf dem Design-Canvas**, Reihe „Community · Crew, Duo, Duell, Train Together“: A Lagerfeuer (`CrewFeuer`), B Duo-Pakt (`CrewDuo`), C Wochen-Duell (`CrewDuell`), D Leiser Feed (`CrewFeed`), E Train Together im Lift-Fenster (`CrewTogether`). Claudes Empfehlung: Crew-Tab = A oben + D darunter, Duell als Karte, Duo = Crew aus zwei, E ins Lift-Fenster. Die Entwürfe zeigen einen fünften Tab „Crew“.

### Code-Review (26.10.2026)

Dokument mit allen Befunden: https://claude.ai/artifact/GFfJXeRt7Zw1sdCtVVJv3G. Sicherheit nach OWASP MASVS: Risiko niedrig (kein Netzwerk, kein Konto, keine Schlüssel, keine Pakete, Git-Historie sauber).
- **Geändert:** Kopf-Kommentar in allen 38 Swift-Dateien plus Erklärungen an schwierigen Stellen (XPLedger, CSV-Leser, Start-Ablauf, Abschluss, Pausentimer). Toter Code entfernt: `volumeTarget`, `StepButtonStyle`, `RecordBook.maxWeight(name:)`, `AppFont.body`. `TestScenarios.swift` steht jetzt in `#if DEBUG`.
- **Wichtigste offene Befunde:** (S1) `fatalError` beim Laden der Datenbank → vor TestFlight `VersionedSchema` + Migrationsplan + Fehlerbildschirm. (S2) `PrivacyInfo.xcprivacy` fehlt (UserDefaults, Datei-Zeitstempel in `BuildInfo.builtAt`). (Q1) Keine Tests für XP/Comeback/Import. (Q2) Abzeichen „4 Wochen Streak“ nutzt die aktuelle statt der längsten Serie. (S3) Strong-Import-Grenzen: erledigt am 26.10.2026. **S1, S2, S6, Q2, Q3, Q4, Q7 umgesetzt am 26.10.2026 (ungetestet).** Offen: Q1 Tests, Q5 `persistentModelID`, Q6 verschluckte Fehler, Q8 Strict Concurrency, Q9 Vorlagen-Namen. Doppelten Code zusammenführen hat laut Joshi keine Priorität, solange es keinen konkreten Vorteil bringt.
- Doppelter Code (Einstellungs-Schlüssel als Text, Kalender, Rekord-Suche, Gold-Schriftfarbe) ist im Dokument aufgelistet, aber bewusst nicht umgebaut.

### Abzeichen dauerhaft speichern (entschieden am 26.10.2026: Option 1, noch nicht gebaut)
Joshi will: Ein einmal verdientes Abzeichen bleibt für immer, jedes Abzeichen gibt es nur einmal. Heute werden Abzeichen bei jedem Öffnen aus dem Verlauf berechnet und können durch ein höheres Wochenziel oder gelöschte Trainings wieder verschwinden.
- **Entscheidung (Option 1):** Nur die Freischaltung speichern (Abzeichen-ID + Datum), als eigener Datentyp in der Datenbank über `SchemaV2` mit Migration. XP, Level und Streak bleiben aus dem Verlauf berechnet. Verworfen: alles speichern (XP als Buchungen; Fehler und Regeländerungen wären nicht mehr rückwirkend korrigierbar) und Wochen-Zwischenstände (nur Tempo, löst das Problem nicht).
- **Regel 1:** Beispiel-Trainings (`isDemo`) zählen nie für Abzeichen. Sonst bekäme jeder neue Nutzer sofort Abzeichen aus den Beispieldaten.
- **Regel 2:** Bei „Beispieldaten löschen“ und „Strong-Import entfernen“ werden die Abzeichen einmal neu geprüft: Was aus den verbliebenen echten Trainings verdient ist, bleibt, der Rest verschwindet. Bei jedem anderen Löschen, Bearbeiten oder höheren Wochenziel bleiben gespeicherte Abzeichen.
- Voraussetzung erfüllt: Der erste Start mit `SchemaV1` hat am 26.10.2026 geklappt. Kann jetzt gebaut werden.

### Später: Pausen-Timer mit Ton (Joshi, 26.10.2026)
Heute gibt es am Pausenende in der App nur Vibration, außerhalb der App die Mitteilung mit Standardton. Gewünscht: ein eigener Ton am Pausenende, auch wenn die App offen ist. Zu klären: Ton auch bei Stummschalter? (`AVAudioSession`-Kategorie, z. B. `.ambient` respektiert den Stummschalter), eigener kurzer Sound statt Systemton, Einstellung zum Abschalten.

### Idee: Winter Arc als Community-Challenge mit Gewinnspiel (Joshi, 27.10.2026, noch nicht entschieden)
Alle Nutzer machen dieselbe Challenge, wer sie schafft, nimmt an einem Gewinnspiel teil. Einschätzung von Claude:
- **Kein eigener Server nötig.** Die Challenge selbst rechnet die App lokal aus dem Verlauf (wie XP). Für das Gewinnspiel reicht die öffentliche CloudKit-Datenbank (gleicher Container wie In-App-Feedback).
- **Ablauf mit wenig Daten:** Nach geschaffter Challenge Knopf „Am Gewinnspiel teilnehmen“ (freiwillig, Teilnahmebedingungen bestätigen) → App schreibt ein Los mit zufälligem Code nach CloudKit (nur Joshi kann lesen, ein Los pro iCloud-Konto). Joshi zieht die Gewinner, veröffentlicht die Gewinner-Codes in einem öffentlichen Datensatz, die App zeigt „Gewonnen“ an, der Gewinner meldet sich mit dem Code. Erst dann gibt es Kontaktdaten.
- **Schummeln:** nicht wirklich verhinderbar, auch mit Server nicht (Sätze kann man immer erfinden). Abmildern: nur live in der App erfasste Trainings im Zeitraum zählen (keine Importe, keine nachträglich angelegten), Preise eher klein.
- **Pflichten:** Apple 5.3.1/5.3.2 (Gewinnspiel vom Entwickler selbst, offizielle Regeln in der App, Hinweis dass Apple nicht Sponsor ist); Teilnahmebedingungen; Datenschutzerklärung und `NSPrivacyCollectedDataTypes`; Mindestalter festlegen. Kostenlose Teilnahme ohne Kauf ist in Deutschland nach Claudes Kenntnis kein Glücksspiel (kein Einsatz); keine Rechtsberatung.
- **Voraussetzungen:** Developer Account, CloudKit, Events-Funktion mit Abzeichen (noch nicht gebaut). Ein eigener Server wird erst nötig für geprüfte Ranglisten, Android oder Influencer-Communities.
- **Nachfragen Joshi (27.10.2026):** Die 100-Teilnehmer-Grenze gilt für `CKShare` (Crew-Freigaben), nicht für die öffentliche CloudKit-Datenbank; dort keine Nutzerobergrenze, Speicher wächst laut Apple mit der Nutzerzahl (TN2241, 2016, aktuelle Werte prüfen). Gewinnspiel nur mit Abo: riskant (USA: ohne kostenlosen Alternativ-Weg illegale Lotterie; Apple 5.3.4). Empfehlung: Winter Arc und Verlosung kostenlos für alle, Abo verkauft sich über weitere Funktionen.
- **Abgleich mit IHK-Merkblättern Düsseldorf und Ostwestfalen (Stand 01/2026):** Teilnahme darf nicht von einem Einsatz abhängen, sonst genehmigungspflichtig; Kosten in Preise eingerechnet = verdecktes kostenpflichtiges Gewinnspiel. Kopplung an einen Kauf ist nicht mehr generell verboten, nur im Einzelfall nach § 3 Abs. 2 UWG (hoher Anreiz, hoher Preiswert). Teilnahmebedingungen nach §§ 5, 5a UWG: klar, vor der Teilnahme leicht zugänglich, dauerhaft abrufbar, mit Zeitraum und Gewinnerermittlung; Preise nicht irreführend beschreiben. Online zusätzlich Anbieterangaben nach § 5 DDG. DSGVO: nur nötige Daten (Art. 5, 6 Abs. 1 lit. b), Information nach Art. 13, Teilnahme nicht an Werbe-Einwilligung koppeln. Bei Minderjährigen strenger (festes Mindestalter keine Pflicht, aber empfohlen). Folgen bei Verstößen meist Abmahnung. Gewinnsteuern behandeln die Merkblätter nicht.
- **Geld verdienen (Vorschlag Claude, 27.10.2026):** erst nach dem Freundetest. Reihenfolge: Freundetest → Winter Arc kostenlos, möglichst mit Sponsor für Preise → Pro-Abo mit Jahres- und Lifetime-Option (Kern und Statistik bleiben frei; Pro = Challenges/Events, Crew, tiefere Auswertungen, Widgets/Watch, Designs). Weitere Hebel: gesponserte Challenges ohne Tracking, Programme mit Influencern (Umsatzteilung), Kosmetik, später B2B mit Studios (bräuchte Server). Nicht: Werbung mit Tracking, Daten verkaufen, heute Freies sperren. Vorher Gewerbe, Impressum, Steuerfragen klären.

### Idee: Cardio-Challenges pro Woche
Joshi möchte Cardio über wöchentliche Cardio-Challenges belohnen. Die App kann Cardio bisher nicht erfassen. Nötig wäre entweder eine einfache Cardio-Eingabe (Art + Minuten) oder später Apple Health.

### Idee: Makro-Tracker (Joshi, 27.10.2026, später)
Joshis Motivation: Gym- und Makro-Tracker sind heute getrennte Apps mit je einem Abo; eine App mit einem Abo für beides. Einschätzung von Claude: technisch machbar, aber eigentlich ein zweites Produkt (Datenbank-Pflege ist der Hauptaufwand). Quellen: BLS 4.0 (Max Rubner-Institut, 7.140 Lebensmittel, inzwischen ohne Lizenzgebühr, genaue Lizenz noch prüfen; keine Markenprodukte), Open Food Facts (Barcodes, ODbL, Nutzerdaten ohne Gewähr, API max. 15 Produkt- bzw. 10 Suchanfragen pro Minute und IP, eigener User-Agent nötig). Live-Abfragen schicken Daten vom iPhone weg („Fair & privat“, Privacy Manifest). Keine XP fürs Weniger-Essen. Vorschlag in Stufen: 1. Apple Health lesen (Makros aus Yazio/MFP anzeigen), 2. nur Eiweiß, 3. voller Tracker mit Barcode-Scanner. Im Freundetest fragen, ob und womit die Tester Ernährung tracken. „Coming Soon“-Fenster: höchstens in TestFlight, im App Store riskant (Platzhalter-Funktionen).

## Offene Punkte

1. **Wochen-Quests festlegen** (Vorschläge und Abstimmung siehe „Weekly Challenges und Community“), **danach Winter Arc:** welche Quests es gibt (inkl. Cardio-Challenges und „Gut erholt“), dazu das erste Event Winter Arc (Zeitraum, Ziel, Abzeichen, ca. 500 XP am Ende). Danach Platzhalter in `QuestPool.all` ersetzen und Events mit Abzeichen umsetzen, relativ früh.
2. XP-System und Comeback C + D auf dem Mac testen (seit 25.10.2026 umgesetzt, ungetestet).
3. Ruhetag positiv anzeigen („Ruhetag. Deine Muskeln wachsen jetzt.“), noch nicht umgesetzt.
3a. **Befunde aus dem Code-Review** (Abschnitt „Code-Review“): S1, S2, S3, S6, Q2, Q3, Q4, Q7 erledigt (26.10.2026). Als Nächstes Q1 Tests (braucht einmal Xcode für das Test-Target).
3b. Offene Punkte aus der Design-Kritik Dashboard (siehe Abschnitt oben): Dynamic Type, Glas auf Inhaltskarten, Schnellstart, leerer Zustand. (Quest-Fortschritt ist mit B1 erledigt.)
4. PR-Animation nach dem Training.
5. ~~CSV-Export~~ erledigt am 26.10.2026 (Einstellungen → Daten).
6. Kurz-Vorlagen als mögliche nächste Idee.
7. Später: Crew mit Duo-Pakt, Wochen-Duell und Train Together (Konzept siehe oben), Apple Watch, Apple Health.
8. **In-App-Feedback über CloudKit bauen** (siehe Abschnitt oben), sobald der Developer Account da ist. Dazu „CSV importieren“ im Feedback-Dashboard.
9. Test mit Freunden über TestFlight. Dafür braucht es den Apple Developer Account (99 $ pro Jahr), kommt laut Joshi in den nächsten Tagen. Ein späteres Abo wird überlegt, die App vielleicht zuerst kostenlos.
10. **Ladebildschirm / Laden im Hintergrund (Joshis Wunsch, langfristig):** Beim Start liest die App alle Trainings aus SwiftData (489 ms bei 336 Trainings). Ein reiner Ladebildschirm hilft nur, wenn das Lesen nicht mehr den Haupt-Thread blockiert, sonst friert auch der Ladebildschirm ein. Also: Daten in einem Hintergrund-`ModelContext` lesen, `WorkoutSnapshot`s bauen (sind reine Werte), Ergebnis an die Oberfläche geben; währenddessen Dashboard mit Platzhaltern (Skeleton) statt eigenem Ladebildschirm. `xp(for:)` müsste dafür über `persistentModelID` statt `ObjectIdentifier` laufen.
