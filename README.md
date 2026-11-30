# GymApp

Gamifizierte Fitness-Tracking-App für iPhone (SwiftUI + SwiftData). Ziel: Leuten helfen, im Gym dranzubleiben.

Design-Richtung: **Ember × Pulse × Glas × Lab**. Reduziert seit 02.11.2026: ein Akzent plus eine Datenfarbe mit wählbaren Paletten, im Dunkelmodus OLED-Schwarz, Liquid Glass (ab iOS 26, darunter Material-Glas) nur auf Knöpfen und Leisten, 3D-Buttons, Flammen-Streak, Statistik-Tab. Light und Dark Mode.

## Was die App kann (v0.2)

| Bereich | Inhalt |
|---|---|
| **Heute** (Dashboard) | Begrüßung mit Namen; jede Statistik öffnet per Tipp eine Großansicht; über „Heute anpassen“ wählbar: zwei kleine Quadrate neben dem großen Wochen-Quadrat (Standard Streak und Rekorde) und die Karten darunter (Standard Kraftkurve der häufigsten Übung und Wochen-Quests); Bento-Raster, Wochen-Quests mit Fortschritt; Hauptbutton fest unten („Training starten“, bei laufendem Training „Training fortsetzen“); nach einer längeren Pause Comeback-Ansicht |
| **Training starten** | Vorschlag des Tages aus dem eigenen Wochenplan (nur Vorschlag), freies Training (leer), eigene Vorlagen anlegen und bearbeiten mit Wochentagen, Vorlagen (Ganzkörper A und B, Oberkörper, Unterkörper; bei Installationen vor dem 27.10.2026 noch Push / Pull / Beine), letztes Training wiederholen |
| **Workout-Übersicht** | Nach unten wischen minimiert das laufende Training; Name direkt oben eintragen; Übungen hinzufügen, mit ↑ / ↓ verschieben, entfernen (auch mit erledigten Sätzen, nach Rückfrage); Übungsbibliothek mit Suche und Muskel-Filter (ganze Zeile tippbar); eigene Übungen über „+“ mit Name, Gerät und Muskelgruppe; als Vorlage speichern |
| **Lift-Fenster** | Sätze mit Haptik abhaken; Gewicht/Wdh. per Tipp auf die Zahl eintippen, − / + mit Schritten je Gerät (Langhantel 2,5 · Kurzhantel 2 · Maschine/Kabel 5 · Körpergewicht 1,25 kg, optional immer 1,25 kg), gedrückt halten zählt schnell weiter; Werte vom letzten Mal vorausgefüllt, Satz hinzufügen / löschen (lange drücken), erledigte Sätze per Tipp korrigieren, Übung über „…“ entfernen, Notiz pro Übung (z. B. Einstellung der Maschine), Seiten getrennt tracken pro Übung (Wdh. links/rechts, Hinweis bei mehr als 2 Wdh. Unterschied, Rekorde pro Seite), Pausentimer, Rekord-Erkennung mit Bonus-XP; Technik-Fotos (Start/Ende im Wechsel, einklappbar) mit „Tipps“ zu jeder Standard-Übung |
| **Pausentimer** | Live Activity auf dem Sperrbildschirm und in der Dynamic Island, Mitteilung „Pause vorbei“, −15 s / +15 s / Überspringen, Vibration wenn die Pause in der App abläuft |
| **Abschluss** | XP zählen hoch, XP-Aufschlüsselung, Level-up, neue Rekorde, Streak; im Comeback mit Muscle Memory ×2 und „Level X zurückerobert“ |
| **Statistik** | Kennzahlen, Volumen pro Woche, Kraftkurve (e1RM) pro Übung über 4 W / 12 W / 1 J / Alle (seit dem ersten Training), Trainingskalender, Muskelbalance (Zielbereiche je Muskelgruppe), stagnierende Lifts mit Alternativen |
| **Verlauf** | Alle Trainings, Wischen zum Löschen; Tippen öffnet die Ansicht (Kennzahlen, Übungen, Sätze, Rekorde), „Bearbeiten“ öffnet das Bearbeiten-Fenster (Name, Übungen, Sätze; Beginn und Dauer fest) |
| **Erfolge** | Level und Abzeichen |
| **Community** | Train Together per SharePlay: gemeinsamer Plan, jeder trackt seine eigenen Sätze, Übungen auch nur für sich, Partner-Leiste, „Du bist dran“, „Zusammen trainiert“ im Abschluss und Verlauf, Gewichte nur mit „Gewichte zeigen“. Crews per iCloud: Freundesgruppen bis 20 Leute per Link oder QR-Code, Lagerfeuer, leiser Feed, Challenges aus Vorlagen, Melden und Ausblenden; keine Gewichte, keine Übungen. Challenges für alle als Vorschau („Bald“) |
| **Einstellungen** (Zahnrad) | Erscheinungsbild System / Hell / Dunkel, Farbe (Ember, Nur Ember, Eis, Salbei, Rosé), Sprache System / Deutsch / English, Wochenziel, Standard-Pause, Einführung ansehen, Instagram & Co. umleiten (Anleitung für eine Kurzbefehl-Automation, die ablenkende Apps im Training zurück zu Rerack schickt), Strong-Import, CSV-Export, Beispieldaten löschen (nur bei alten Installationen sichtbar) |
| **Strong-Import** | Einstellungen → Daten → „Aus Strong importieren“: CSV-Export aus Strong wählen, Vorschau (Trainings, Zeitraum, Sätze), kg/lbs, Import. Aufwärmsätze werden übersprungen, Übungen zugeordnet oder als eigene angelegt, doppelte Trainings erkannt. Läuft nur auf dem iPhone. Unter Einstellungen → Daten → „Strong-Import entfernen“ lässt sich alles aus Strong wieder löschen, eigene Trainings bleiben |
| **CSV-Export** | Einstellungen → Daten → „Trainings exportieren (CSV)“: alle abgeschlossenen Trainings im Strong-Format plus Muskelgruppe und Gerät, gespeichert, wo du willst (z. B. Dateien, iCloud Drive). Lässt sich über „Aus Strong importieren“ wieder einlesen, z. B. auf einem neuen iPhone. Schutz gegen Formel-Injection in Excel/Numbers |

Beim ersten Start zeigt die App eine **Einführung** in vier Schritten: worum es geht, Name (freiwillig), eigenes Wochenziel, optional Strong-Import. Danach startet man bei null, es gibt keine Beispiel-Trainings mehr (seit 27.10.2026). Dashboard und Erfolge erklären vor dem ersten Training, wofür es XP gibt. Die Einführung lässt sich unter **Einstellungen → Einführung ansehen** erneut öffnen.

In Builds direkt aus Xcode gibt es zusätzlich **Einstellungen → Entwicklung → Testszenarien**: Beispieldaten für typische Fälle (Wochenziel fast geschafft, Comeback nach Pause, Veteran mit langer Pause, leerer Start). Eigene Trainings bleiben dabei erhalten. In TestFlight und im App Store ist der Punkt nicht sichtbar.

## Auf dem Mac starten

Voraussetzungen: Mac mit **Xcode 16 oder neuer** (für ein iPhone mit iOS 26: Xcode 26).

1. Projekt auf den Mac holen (GitHub Desktop, `git clone` oder Ordner kopieren).
2. `GymApp.xcodeproj` doppelklicken.
3. Links das Projekt **GymApp** wählen → **Signing & Capabilities** → bei **Team** deine Apple-ID auswählen (kostenlos reicht zum Testen). Das für **beide Targets** machen: **GymApp** und **RestTimerWidget**.
   Falls Xcode meckert, dass die Bundle-ID vergeben ist: `de.joshi.gymapp` ändern, z. B. in `de.deinname.gymapp`.
4. Oben als Ziel einen iPhone-Simulator oder dein per Kabel verbundenes iPhone wählen → **▶ Run** (⌘R).
5. Beim ersten Start auf dem echten iPhone: **Einstellungen → Allgemein → VPN & Geräteverwaltung** → Entwickler-App vertrauen. Bei iOS 16+ zusätzlich **Datenschutz & Sicherheit → Entwicklermodus** einschalten.

Neue Swift-Dateien im Ordner `GymApp/` erkennt Xcode automatisch (synchronisierter Ordner), es muss nichts von Hand hinzugefügt werden.

**Falls sich das Projekt nicht öffnen lässt:** Mit XcodeGen neu erzeugen:
```bash
brew install xcodegen
xcodegen
```

Fotos der Übungen: [free-exercise-db](https://github.com/yuhonas/free-exercise-db), gemeinfrei (Unlicense), in `Assets.xcassets/Exercises`.

## Ordnerstruktur

```
Shared/             Daten der Live Activity (App + Widget)
RestTimerWidget/    Widget-Erweiterung: Pausentimer auf Sperrbildschirm & Dynamic Island
GymApp/
├── App/            Einstieg, Tab-Navigation, Workout-Koordinator
├── Design/         Farben (Light/Dark), Schrift, Glas-Karte, 3D-Button, Ringe, Haptik
├── Model/          SwiftData-Modelle, Übungsbibliothek, Vorlagen, Testszenarien
├── Logic/          ProgressEngine: XP, Level, Streak, Rekorde, Quests, Statistiken; ActivityStore/ActivityQuests: Cardio, Schritte, Apple Health
└── Features/
    ├── Dashboard/
    ├── Workout/    Start-Sheet, Übersicht, Übungsbibliothek, Ablauf, Abschluss
    ├── Lift/       Lift-Fenster
    ├── Stats/
    └── Profile/    Verlauf, Erfolge
```

## Spielregeln (XP)

| Aktion | XP | Regel |
|---|---|---|
| Satz erledigt | 5 | max. 25 Sätze pro Training |
| Training abgeschlossen | 100 | ab 3 Sätzen, max. 1 volles Training pro Tag |
| Neuer Rekord | 25 | max. 2 pro Training |
| Wochenziel erreicht | 250 | einmal pro Woche; zählt nur volle Trainings (ab 3 Sätzen, max. 1 pro Tag), ebenso die Streak |
| Startschritte (einmalig) | je 50 | Einführung abgeschlossen, Wochenziel festgelegt, Apple Health verbunden; dazu Abzeichen „Angekommen“ |
| Wochen-Quest „Früher Start“ | 50 | erstes volles Training bis Mittwoch; nur wer in den letzten 8 Wochen schon mal Mo–Mi trainiert hat (oder gar nicht) |
| Wochen-Quest Cardio | 75 | 2× mind. 20 Min., aus Apple Health, selbst eingetragen oder mit dem Cardio-Timer im Training |
| Wochen-Quest Schritte | 50 | an 4 Tagen mind. 8.000 Schritte, nur über Apple Health |
| Level-Kosten | 800 + 200 × (Level − 1) | |

XP werden aus dem Verlauf berechnet (`XPLedger` in `ProgressEngine.swift`). Gespeichert werden nur erledigte Cardio- und Schritte-Quests und eigene Cardio-Einträge (`ActivityStore`, Datei `activity.json`, nicht in der Datenbank).
Rekord = mehr Wiederholungen bei gleichem Gewicht oder ein neues Maximalgewicht.
Streak = Wochen in Folge mit erreichtem Wochenziel. Die laufende Woche bricht die Serie nicht.

**Pausen und Comeback:** Die ersten 14 Tage ohne Training kosten nichts. Danach −1 Level pro weitere volle 14 Tage, höchstens −3 Level. Der Verlust ist so gedeckelt, dass man mit Muscle Memory nach höchstens 8 Wochen wieder auf der Bestmarke ist (bei hohen Leveln also weniger als −3). Der Fortschritt im Level bleibt erhalten, die Bestmarke auch. Bis die Bestmarke wieder erreicht ist, gibt es doppelte XP (Muscle Memory). Das Dashboard zeigt dann die Comeback-Ansicht mit Schatten-Ring und 14-Tage-Leiste, der Abschluss die XP-Aufschlüsselung mit „Muscle Memory ×2“.

## Nächste Schritte

- Drag & Drop zum Umsortieren
- Streak-Freeze
- Apple Watch & Apple Health
- Später: Crew / Team-Ziele

Onboarding-Bild (`Assets.xcassets/onboarding-hero.imageset`): KI-erzeugt mit Higgsfield (Nano Banana Pro, 02.11.2026). Prompt: „Photorealistic close-up of a loaded barbell resting in the steel J-hooks of a squat rack in an empty, dark gym at night. Low-key lighting: one warm ember-orange rim light glancing across the knurled bar and the edge of the matte black plates. The background falls off to pure black, and the bottom third of the frame fades completely into solid black. Calm, quiet, the moment after a hard set. Chalk dust lingering faintly in the light. 35mm lens, shallow depth of field, fine film grain. No people, no text, no logos, no brand names.“

## Lizenz

Der Code steht unter der MIT-Lizenz (`LICENSE`). Beigelegtes Material anderer:

- Übungsfotos in `Assets.xcassets/Exercises`: [free-exercise-db](https://github.com/yuhonas/free-exercise-db), gemeinfrei (Unlicense).
- Skills in `.claude/skills`: MIT der jeweiligen Autoren, Lizenztexte liegen dabei (`LICENSE-emilkowalski-skills`, `ui-ux-pro-max/LICENSE`).
- App-Icon, Abzeichen und Onboarding-Bild: KI-erzeugt mit Higgsfield, Prompts in `design/`.
