---
target: Main App (Dashboard Heute)
total_score: 23
max_score: 36
na_heuristics: 9
p0_count: 0
p1_count: 3
target_identity: "file:/home/claude/fitnesstracker/GymApp/Features/Dashboard/DashboardView.swift"
target_fingerprint: "sha256:d982879f8ed29e47c4f12f5c9e8ad9fa50ab620c6b1307c25624dc4da5ef1b0d"
target_path: /home/claude/fitnesstracker/GymApp/Features/Dashboard/DashboardView.swift
timestamp: 2026-10-25T21-51-52Z
slug: gymapp-features-dashboard-dashboardview-swift
---
Method: design review only (detector not applicable, native platform)
Ziel: Hauptscreen „Heute“ (GymApp/Features/Dashboard/DashboardView.swift, mit ComebackDashboard.swift). Evidenz: Quellcode und Design-Canvas, kein Simulator (Cloud-Umgebung ohne Xcode).

## Design Health Score
| # | Heuristik | Score | Kernproblem |
|---|---|---|---|
| 1 | Sichtbarkeit des Systemstatus | 3 | Laufendes Training sichtbar, Wochenziel klar; Quests zeigen nur erledigt/offen, keinen Fortschritt (4/6 Sätze) |
| 2 | Passung zur echten Welt | 3 | „Volumen 87 %“ ist abstrakt (Ziel = Schnitt + 5 %), „Wo.“ abgekürzt |
| 3 | Kontrolle und Freiheit | 3 | Kaum Fallen; Start öffnet ein Sheet, Fortsetzen ist eindeutig |
| 4 | Konsistenz und Standards | 2 | Streak und Level doppelt in verschiedenen Formaten, Quest-Kästchen sehen tippbar aus, sind es aber nicht, Glas auf Inhaltskarten |
| 5 | Fehlervermeidung | 3 | Wenig Eingaben, nichts Destruktives auf dem Screen |
| 6 | Wiedererkennen statt Erinnern | 3 | Ringe haben eine Legende, aber Volumen-Ring braucht Wissen über das Ziel |
| 7 | Flexibilität und Effizienz | 2 | Kein Schnellstart (letzte Vorlage, Lange-Drücken, Widget, App-Kurzbefehl) |
| 8 | Ästhetik und Minimalismus | 2 | 7 Blöcke, drei davon wiederholen Werte; Volumen konkurriert mit Erscheinen |
| 9 | Fehler erkennen und beheben | n/a | Screen hat keine Fehlerzustände |
| 10 | Hilfe und Dokumentation | 2 | Comeback erklärt sich gut, XP und Volumenziel nirgends erklärt |
| **Summe** | | **23/36** | **Acceptable (64 %)** |

## Design Specificity Verdict
LLM: Deutlich eigener als Standard-Fitness-Apps. Wochen-Streak statt Tages-Streak, Comeback-Ring mit goldenem Schatten der Bestmarke und die Kopie „Noch 2 Trainings bis zu deinem Wochenziel“ kommen direkt aus dem Leitprinzip. Der Rest des Screens ist dagegen austauschbar: Aktivitätsringe nach Apple-Fitness-Muster, darunter ein Stapel gleich gestalteter Glaskarten (Streak, XP, Volumen, Quests) mit einheitlichem Radius. Die eigene Idee (verzeihen statt bestrafen) zeigt sich nur im Comeback-Fall, im Normalzustand nicht.
Deterministic scan: not applicable (native platform).

## Priority Issues
- [P1] Keine Dynamic Type. 165 feste `.font(.system(size:))`, Wochentags-Buchstaben mit 10 pt (unter iOS-Untergrenze 11 pt), Fußnote 11 pt. Wer große Schrift eingestellt hat, bekommt nichts. Fix: AppFont auf Textstile umstellen (`.system(.body, weight:)`, `Font.custom(..., relativeTo:)`), Zahlen mit `@ScaledMetric`, Ringgröße mitskalieren, bei Accessibility-Größen Karten untereinander statt nebeneinander. Command: /impeccable typeset, dann /impeccable adapt.
- [P1] Volumen-Ring widerspricht dem Leitprinzip. Ziel ist automatisch Schnitt der letzten 4 Wochen + 5 %. Wer sein Wochenziel schafft, sieht trotzdem einen unvollen Ring; jede Woche soll mehr Gewicht bewegt werden. Das ist genau der Druck, den die App vermeiden will („Erscheinen zählt mehr als Stärke oder Masse“). Fix: Volumen aus den Ringen und der Volumenkarte ins Statistik-Tab (Lab) verschieben, Dashboard auf Erscheinen fokussieren. Command: /impeccable distill.
- [P1] Doppelte Werte und zu viele Blöcke. Streak steht zweimal („3 Wochen“ in der Pille, „3 Wo.“ in der Karte), Level zweimal (Pille und XP-Karte), Quests zweimal (Ring-Legende und Quest-Karte). 7 Blöcke auf dem Startscreen, Kopfzeile, Überschrift und Ringe konkurrieren um den ersten Blick. Fix: Pillen oder Karten streichen, eine klare Reihenfolge: Wochenziel (Hero) → Quests → kompakte Streak/XP-Zeile. Command: /impeccable distill, dann /impeccable layout.
- [P2] Ruhetage fühlen sich wie Rückstand an. An trainingsfreien Tagen steht „Noch 2 Trainings bis zu deinem Wochenziel“ mit leerem Ring. Der geplante Ruhetag-Zustand („Ruhetag. Deine Muskeln wachsen jetzt.“) fehlt (offener Punkt 3). Fix: Ist man im Plan, Ruhetag-Überschrift und ruhigere Ringdarstellung. Command: /impeccable onboard (Zustände) oder /impeccable clarify.
- [P2] Quest-Zeilen sehen aus wie Checkboxen, sind aber automatisch. Nutzer tippen darauf und nichts passiert; Fortschritt (4/6 Sätze Beine) fehlt. Fix: Kästchen durch Fortschrittsanzeige ersetzen (kleiner Balken oder „4/6“), erledigt mit Häkchen-Symbol ohne Rahmen. Command: /impeccable clarify.

## Persona Red Flags
Casey (Mobile, einhändig, kurz vor dem Training): Start-Button sitzt jetzt richtig unten. Aber um zu sehen, was diese Woche noch fehlt, muss Casey Ringe, Legende und Quests lesen; die eine Zahl, die zählt (noch 2 Trainings), steht nur als Satz oben.
Jordan (Erstnutzer): Nach dem Löschen der Beispieldaten: 0-Ringe, „0 Wo.“, „0 XP“, flache Volumenkurve. Nichts erklärt, was Level, Quests oder Volumen-% bedeuten. „Volumen 0 %“ wirkt wie ein Fehler.
Sam (VoiceOver, große Schrift): Ringe und Wochenpunkte haben gute Labels. Aber feste Schriftgrößen ignorieren die Textgröße komplett, 10-pt-Buchstaben sind kaum lesbar, und weiße Schrift auf Orange im Hauptbutton hat im Dark Mode nur 2,9:1 Kontrast.

## Minor Observations
- Liquid Glass liegt auf allen Inhaltskarten. Apple sieht Glas für die schwebende Bedienebene vor (Leisten, Buttons), nicht für Inhalt. Das lässt Karten auf iOS 26 milchig und kontrastärmer wirken.
- Volumen-Fußnote „Vorwoche im Vergleich zur Woche davor“ ist schwer verständlich; der Trend bezieht sich nicht auf die angezeigte aktuelle Woche.
- Kopfzeile ohne Titel; „Heute“ steht nur im Tab. Datum + Satz übernehmen die Rolle, das ist okay, aber der Screen hat keinen Large Title wie iOS-Hauptscreens.
- Kein Schnellstart: Lange-Drücken auf den Startbutton für „Letztes Training wiederholen“ wäre ein billiger Gewinn.

## Questions to Consider
- Was, wenn der Startscreen nur eine Frage beantwortet: Bin ich diese Woche im Plan?
- Braucht der Startscreen überhaupt Volumen, wenn Erscheinen mehr zählt als Masse?
- Wie sieht ein Ruhetag aus, der sich wie ein Erfolg anfühlt?
