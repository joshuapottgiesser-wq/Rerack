//
//  DailyTips.swift
//
//  Tipp des Tages auf dem Heute-Tab (Joshi, 05.11.2026). Ersetzt den Satz „Noch X Trainings bis zu deinem
//  Wochenziel“, weil das Wochen-Quadrat direkt darunter dasselbe zeigt. Ein Tipp pro Kalendertag, für alle
//  gleich und ohne Zufall: Wer die App mehrmals am Tag öffnet, sieht denselben Text.
//  Ausgerichtet auf erfahrene Lifter, dazu ein paar Sätze zum Dranbleiben (Leitprinzip).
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
            // Training
            L("Lass 1–2 Wiederholungen im Tank. Die meisten Sätze müssen nicht bis zum Versagen gehen.",
              "Leave 1–2 reps in the tank. Most sets don't need to go to failure."),
            L("Doppelte Progression: erst die Wiederholungen hochziehen, dann das Gewicht.",
              "Double progression: build the reps first, then add weight."),
            L("Aufwärmsätze zählen nicht als Arbeit. Steigere in 2–4 Sätzen bis zum Arbeitsgewicht.",
              "Warm-up sets aren't work. Ramp up to your working weight in 2–4 sets."),
            L("Bei schweren Grundübungen lohnen sich 3 Minuten Pause und mehr.",
              "On heavy compounds, 3 minutes of rest or more pays off."),
            L("Die exzentrische Phase kontrollieren, nicht fallen lassen.",
              "Control the lowering phase, don't just drop the weight."),
            L("Volle Bewegungsamplitude schlägt mehr Gewicht mit halber Strecke.",
              "Full range of motion beats more weight over half the distance."),
            L("Grundübungen zuerst, Isolation am Ende. Da ist der Kopf noch frisch.",
              "Compounds first, isolation last, while your focus is still fresh."),
            L("10–20 harte Sätze pro Muskel und Woche sind für die meisten ein guter Rahmen.",
              "10–20 hard sets per muscle per week is a solid range for most people."),
            L("Jeden Muskel zweimal pro Woche trainieren bringt meist mehr als einmal sehr viel.",
              "Training each muscle twice a week usually beats one huge session."),
            L("Schreib dir auf, was sich schwer angefühlt hat. Die Notiz an der Übung hilft nächstes Mal.",
              "Note what felt heavy. The exercise note helps you next time."),
            L("Seit Wochen gleiches Gewicht? Wechsel den Wiederholungsbereich oder die Variante.",
              "Same weight for weeks? Change the rep range or the variation."),
            L("Alle 4–8 Wochen eine leichtere Woche kann den nächsten Fortschritt freischalten.",
              "A lighter week every 4–8 weeks can unlock your next step forward."),
            L("Kleine Sprünge zählen. 1,25 kg mehr ist auch ein Rekord.",
              "Small jumps count. 1.25 kg more is still a record."),
            L("Bankdrücken: Schulterblätter zusammen und runter, Füße fest am Boden.",
              "Bench press: shoulder blades back and down, feet planted."),
            L("Kniebeuge: Knie folgen den Zehen, der ganze Fuß bleibt am Boden.",
              "Squat: knees track over the toes, the whole foot stays down."),
            L("Kreuzheben: Stange nah am Körper, erst Spannung aufbauen, dann ziehen.",
              "Deadlift: keep the bar close, build tension first, then pull."),
            L("Klimmzüge: aus dem toten Hang starten, Brust zur Stange.",
              "Pull-ups: start from a dead hang, chest to the bar."),
            L("Rudern: Ellbogen zur Hüfte ziehen, nicht nur mit den Armen.",
              "Rows: drive the elbows to your hips, not just with the arms."),
            L("Schulterdrücken: Po und Bauch fest, damit der untere Rücken nicht ins Hohlkreuz geht.",
              "Overhead press: squeeze glutes and core so your lower back stays neutral."),
            L("Seitheben: lieber leichter und sauber als mit Schwung.",
              "Lateral raises: lighter and clean beats heavy with momentum."),
            L("Zug und Druck im Gleichgewicht halten schont die Schultern.",
              "Balancing pulling and pushing keeps your shoulders happy."),
            L("Beine nicht vergessen. Die Muskelbalance im Statistik-Tab zeigt, was zu kurz kommt.",
              "Don't skip legs. Muscle balance in Stats shows what falls behind."),
            L("Einseitige Übungen decken Unterschiede zwischen links und rechts auf.",
              "Single-side exercises reveal differences between left and right."),
            L("Griff fest drücken. Ein starker Griff macht oft den ganzen Lift stabiler.",
              "Squeeze the bar hard. A strong grip often stabilises the whole lift."),
            L("Atmen vor der Wiederholung, Spannung halten, oben ausatmen.",
              "Breathe in before the rep, hold tension, breathe out at the top."),

            // Erholung und Alltag
            L("Schlaf ist dein bester legaler Leistungsbooster. 7–9 Stunden, wenn es geht.",
              "Sleep is your best legal performance booster. Aim for 7–9 hours."),
            L("Etwa 1,6–2,2 g Eiweiß pro kg Körpergewicht reichen für die meisten Ziele.",
              "About 1.6–2.2 g of protein per kg of body weight covers most goals."),
            L("Muskelkater ist kein Maßstab für ein gutes Training.",
              "Soreness isn't a measure of a good workout."),
            L("Ruhetage sind Teil des Plans. Gewachsen wird zwischen den Trainings.",
              "Rest days are part of the plan. Growth happens between sessions."),
            L("Trink vor dem Training ein Glas Wasser. Schon leichter Durst kostet Kraft.",
              "Drink a glass of water before training. Even mild thirst costs strength."),
            L("Spaziergänge an Ruhetagen helfen der Erholung, ohne zu ermüden.",
              "Walks on rest days help recovery without wearing you out."),
            L("Gelenk zwickt? Variante wechseln statt durchbeißen.",
              "Joint feeling off? Switch the variation instead of grinding through."),
            L("Schlecht geschlafen? Gleiche Übungen, weniger Sätze. Hauptsache da.",
              "Slept badly? Same exercises, fewer sets. Showing up is what counts."),

            // Dranbleiben
            L("Ein kurzes Training schlägt ein ausgefallenes.",
              "A short workout beats a skipped one."),
            L("Leg deine Trainingstage fest wie Termine. Was im Kalender steht, passiert eher.",
              "Book your training days like appointments. What's scheduled gets done."),
            L("Pack die Tasche am Abend vorher. Eine Hürde weniger am Morgen.",
              "Pack your bag the night before. One less hurdle in the morning."),
            L("Fortschritt sieht man in Monaten, nicht in Tagen. Schau in den Verlauf.",
              "Progress shows over months, not days. Check your history."),
            L("Eine verpasste Woche ist kein Neustart. Du machst einfach weiter.",
              "A missed week isn't a restart. You just pick up where you left off."),
            L("Zu zweit trainiert man öfter. Lade jemanden zu Train Together ein.",
              "You train more often with a partner. Invite someone to Train Together."),
            L("Setz dir ein Wochenziel, das du auch in einer stressigen Woche schaffst.",
              "Pick a weekly goal you can hit even in a stressful week."),
        ]
    }
}
