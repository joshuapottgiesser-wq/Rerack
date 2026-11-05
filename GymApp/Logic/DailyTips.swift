//
//  DailyTips.swift
//
//  Tipp des Tages auf dem Heute-Tab (Joshi, 05.11.2026). Ersetzt den Satz „Noch X Trainings bis zu deinem
//  Wochenziel“, weil das Wochen-Quadrat direkt darunter dasselbe zeigt. Ein Tipp pro Kalendertag, für alle
//  gleich und ohne Zufall: Wer die App mehrmals am Tag öffnet, sieht denselben Text.
//
//  Ton: wie ein Trainingspartner, der Ahnung hat. Konkret, kurz, gern mit Zahl, keine Kalendersprüche.
//  Inhaltlich in der Richtung von Jeff Nippard (evidenzbasiert: RIR, Dehnung unter Last, echte Progression)
//  und Will Tennyson (Ernährung locker und alltagstauglich). In der App werden keine Namen genannt.
//

import Foundation

enum DailyTips {
    /// Tipp für den Tag, in dem `date` liegt. Wechselt um Mitternacht.
    static func tip(for date: Date = .now, calendar: Calendar = .current) -> String {
        let day = calendar.ordinality(of: .day, in: .era, for: date) ?? 0
        let all = tips
        return all[((day % all.count) + all.count) % all.count]
    }

    private static var tips: [String] {
        [
            // Wie hart
            L("Hör 0–3 Wiederholungen vor dem Versagen auf. Wenn du danach noch locker reden kannst, war der Satz zu leicht.",
              "Stop 0–3 reps short of failure. If you can chat easily afterwards, the set was too light."),
            L("Der letzte Satz einer Isolationsübung darf ruhig bis zum Versagen gehen. Bei Kniebeugen lieber nicht.",
              "Take the last set of an isolation move to failure if you like. Maybe not on squats."),
            L("Wenn die Technik bricht, ist der Satz vorbei. Die verbogene Wiederholung zählt nicht.",
              "When your form breaks, the set is over. The ugly rep doesn't count."),
            L("Hilft dir jemand beim Bankdrücken die halbe Wiederholung hoch, war das seine Wiederholung.",
              "If your spotter lifts half the rep, that was their rep."),

            // Progression
            L("Gleiches Gewicht, eine Wiederholung mehr: Das ist auch Fortschritt. Trag es ein.",
              "Same weight, one more rep: that's progress too. Log it."),
            L("Mehr Gewicht, aber die Stange geht nur noch halb runter? Dann bist du nicht stärker, nur die Strecke ist kürzer.",
              "More weight, but the bar only goes halfway down? You're not stronger, the range just got shorter."),
            L("Bleib ein paar Wochen bei denselben Übungen. Sonst weißt du nie, ob du wirklich stärker wirst.",
              "Stick with the same exercises for a few weeks. Otherwise you'll never know if you're actually getting stronger."),
            L("Oben im Wiederholungsbereich angekommen? Nächstes Mal 2,5 kg drauf und wieder unten anfangen.",
              "Hit the top of your rep range? Add 2.5 kg next time and start from the bottom again."),
            L("Neue Übung: Die ersten zwei Wochen lernst du die Bewegung. Rekorde kommen danach.",
              "New exercise: the first two weeks are for learning the movement. Records come after."),
            L("Seit einem Monat dasselbe Gewicht? Probier eine andere Variante oder einen anderen Wiederholungsbereich.",
              "Stuck on the same weight for a month? Try a different variation or rep range."),
            L("Nach 6–8 harten Wochen mal eine Woche mit halb so vielen Sätzen. Danach geht’s oft wieder vorwärts.",
              "After 6–8 hard weeks, do a week with half the sets. Things often start moving again after that."),

            // Dehnung und Bewegungsumfang
            L("Muskeln wachsen besonders gut in der Dehnung. Unten bei Flys, Curls und RDLs nicht abkürzen.",
              "Muscles grow especially well in the stretch. Don't cut the bottom short on flyes, curls and RDLs."),
            L("Geht beim letzten Satz nichts mehr ganz hoch? Mach noch ein paar halbe Wiederholungen unten in der Dehnung.",
              "Can't do another full rep on your last set? Squeeze out a few half reps down in the stretch."),
            L("Bankdrücken: Die Stange berührt die Brust. Gerade das untere Stück bringt am meisten.",
              "Bench press: touch your chest. The bottom part is where most of the growth comes from."),
            L("Seitheben am Kabel hält auch unten Spannung, wo die Kurzhantel kaum noch etwas tut.",
              "Cable lateral raises keep tension at the bottom, where dumbbells barely do anything."),
            L("Trizeps über Kopf strecken erwischt den langen Kopf besser als nur Pushdowns.",
              "Overhead triceps extensions hit the long head better than pushdowns alone."),
            L("Für den Bizeps in der Dehnung: Scottcurls oder Curls auf der Schrägbank mit hängenden Armen.",
              "To train biceps in the stretch: preacher curls or incline curls with your arms hanging back."),
            L("Beinpresse: So tief, wie dein unterer Rücken am Polster bleibt. Nicht tiefer.",
              "Leg press: go as deep as your lower back stays on the pad. No deeper."),

            // Technik
            L("Kreuzheben: Hüfte nach hinten schieben, nicht nach unten setzen. Es ist keine Kniebeuge.",
              "Deadlift: push your hips back, don't sit down. It isn't a squat."),
            L("Rumänisches Kreuzheben: Knie leicht gebeugt, Po nach hinten, bis die Beinbeuger richtig ziehen. Der Boden ist egal.",
              "RDL: soft knees, hips back until your hamstrings really pull. Touching the floor doesn't matter."),
            L("Klimmzüge noch zu schwer? Hochspringen und 3–5 Sekunden langsam runterlassen.",
              "Pull-ups still too hard? Jump up and lower yourself for 3–5 seconds."),
            L("Beim Rudern Brust auf das Polster. Dann arbeitet der Rücken und nicht der Schwung.",
              "On rows, put your chest on the pad. Then your back does the work, not momentum."),
            L("Bankdrücken: Schulterblätter zusammen und runter, Füße fest auf den Boden. Erst dann ausheben.",
              "Bench: shoulder blades back and down, feet planted. Then unrack."),
            L("Aufwärmen: zwei, drei Sätze mit steigendem Gewicht. Du sollst vor dem ersten Arbeitssatz nicht schon müde sein.",
              "Warm-up: two or three sets with rising weight. You shouldn't be tired before your first working set."),
            L("Pause bei Kniebeugen und Kreuzheben: ruhig 3 Minuten. Bei Curls reicht eine.",
              "Rest on squats and deadlifts: 3 minutes is fine. One is enough for curls."),
            L("Wenig Zeit? Mach Supersätze aus Übungen, die sich nicht stören, zum Beispiel Curls und Trizepsdrücken.",
              "Short on time? Superset moves that don't compete, like curls and pushdowns."),

            // Ernährung
            L("Etwa 1,6–2,2 g Eiweiß pro kg Körpergewicht. Mehr bringt kaum noch was.",
              "Around 1.6–2.2 g of protein per kg of body weight. More barely adds anything."),
            L("Zum Aufbauen reichen 150–250 kcal über deinem Bedarf. Alles darüber landet meistens auf den Hüften.",
              "To build muscle, 150–250 kcal above maintenance is enough. Anything more usually ends up on your waist."),
            L("Diät heißt nicht hungern. Kleines Defizit, viel Eiweiß, und Essen, das dir wirklich schmeckt.",
              "Dieting doesn't mean starving. Small deficit, lots of protein, and food you actually enjoy."),
            L("Skyr, Magerquark, Eiklar: viel Eiweiß, wenig Kalorien und du bist lange satt.",
              "Skyr, Greek yogurt, egg whites: lots of protein, few calories, and they keep you full."),
            L("Ob du drei oder sechs Mahlzeiten isst, ist fast egal. Die Eiweißmenge am Tag zählt.",
              "Three meals or six barely matters. Your total daily protein does."),
            L("Proteinpulver ist einfach Eiweiß zum Trinken. Praktisch, aber kein Muss.",
              "Protein powder is just protein you can drink. Handy, not required."),
            L("Kreatin: 3–5 g täglich, egal zu welcher Uhrzeit. Wirkt, aber eben nur ein bisschen.",
              "Creatine: 3–5 g a day, any time. It works, just not a lot."),
            L("Dein Gewicht schwankt jeden Tag um ein, zwei Kilo. Schau auf den Schnitt der Woche.",
              "Your weight swings a kilo or two every day. Look at the weekly average."),

            // Erholung und Alltag
            L("Unter 6 Stunden geschlafen? Dann ist heute vielleicht kein Tag für Rekordversuche.",
              "Slept under 6 hours? Maybe today isn't the day for a PR attempt."),
            L("Muskelkater sagt fast nichts darüber, ob das Training gut war.",
              "Soreness says almost nothing about whether the workout was good."),
            L("Zwei, drei Mal Cardio pro Woche kostet dich keine Muskeln.",
              "Two or three cardio sessions a week won't cost you muscle."),
            L("Kein Bock? Fahr hin und mach nur die erste Übung. Meistens bleibst du dann doch.",
              "Not feeling it? Go anyway and just do the first exercise. You'll usually stay."),
            L("Eine verpasste Woche ist egal. Wichtig ist, dass die nächste wieder stattfindet.",
              "One missed week doesn't matter. What matters is that the next one happens."),
            L("Fortschrittsfotos alle 4 Wochen, gleiches Licht, gleiche Uhrzeit. Im Spiegel siehst du es nicht.",
              "Progress photos every 4 weeks, same light, same time of day. You won't see it in the mirror."),
        ]
    }
}
