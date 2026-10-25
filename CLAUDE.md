# CLAUDE.md – Projektkontext GymApp

Übergabe für neue Chats. Stand: 25. Oktober 2026. Antworte auf Deutsch, Joshi möchte „Joshi“ genannt werden.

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
- Neue Swift-Dateien im Ordner `GymApp/` erkennt Xcode automatisch (synchronisierter Ordner). Fallback: `project.yml` mit XcodeGen.

## Code-Konventionen

- Texte immer zweisprachig: `L("Deutsch", "English")`. Gespeicherte Übungs- und Muskelnamen sind deutsch und werden mit `Names.show(...)` angezeigt.
- Farben, Schrift und Haptik über `Theme`, `AppFont`, `Haptics` (`GymApp/Design`). Karten mit `.glassCard(...)`, Glas mit `.liquidGlass(in:)`, Hauptbuttons mit `ChunkyButtonStyle`.
- Eingaben begrenzen mit `InputLimits` (0–1000 kg, 1–200 Wdh.).
- Einstellungen über `@AppStorage`: `appLanguage`, `appAppearance`, `weeklyGoal`, `restSeconds`, `fineWeightSteps`, `hideExerciseDemo`.
- Daten bleiben lokal auf dem iPhone (SwiftData), es gibt kein Konto. Das ist Absicht (siehe „Fair & privat“).

## Was die App schon kann

Dashboard, Training starten (frei, Vorlagen, Wiederholen), Workout-Übersicht (Übungen hinzufügen, verschieben, eigene Übungen), Lift-Fenster (Sätze, Gewicht eintippen, Schritte je Gerät, Gedrückthalten, Pausentimer mit Live Activity, Rekorde, Technik-Fotos mit Tipps), Abschluss mit XP, Statistik, Verlauf mit Ansicht und Bearbeiten, Erfolge, Einstellungen (Hell/Dunkel, Sprache, Wochenziel, Pause).
Details stehen in `README.md`.

**Ungetestet seit dem letzten Build:** Technik-Fotos im Lift-Fenster (`ExerciseGuide.swift`, `ExerciseDemo.swift`, Bilder in `Assets.xcassets/Exercises`). Offene Frage dazu: Drückt die Foto-Karte den Bereich „Satz geschafft“ zu weit nach unten?

## Design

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

### Comeback-Design (festgelegt)

Auf dem Canvas in der Reihe „Muscle Memory · eingerostet, nicht verloren“:
- **Dashboard nach einer Pause = Variante C** (`ComebackSchatten`): Ring mit aktuellem Level, Bestmarke als goldener gestrichelter Schatten, 14-Tage-Leiste. Überschrift „Comeback läuft.“, Text: „Keine Sorge, dein Muscle Memory hat nichts vergessen. In zwei Wochen kannst du wieder auf deinem alten Stand sein.“
- **Abschluss = Variante D** (`ComebackXP`): XP-Aufschlüsselung mit „Muscle Memory ×2“, Banner „Level X zurückerobert“.
- A (Glut) und B (Rost) wurden nicht gewählt.

## Offene Punkte

1. **XP-System komplett neu festlegen:** wofür es wie viel XP gibt, Level-Kurve, Levelverlust bei Pausen, Dauer von Muscle Memory. Ausdrücklich später, nicht vorher Comeback-Regeln bauen.
2. Comeback C + D in Swift umsetzen (nach Punkt 1).
3. PR-Animation nach dem Training.
4. CSV-Export.
5. Events (Winter Arc) und Kurz-Vorlagen als mögliche nächste Ideen.
6. Später: Crew mit Duo-Pakt, Apple Watch, Apple Health.
7. Test mit Freunden über TestFlight. Dafür braucht es den Apple Developer Account (99 $ pro Jahr). Ein späteres Abo wird überlegt, die App vielleicht zuerst kostenlos.
