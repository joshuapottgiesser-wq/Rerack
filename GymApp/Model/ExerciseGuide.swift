//
//  ExerciseGuide.swift
//
//  Technik-Anleitungen zu den 25 Übungen der Bibliothek: Fotos (Start und Ende) plus Hinweise
//  und typische Fehler auf Deutsch und Englisch. Eigene und importierte Übungen haben keine Anleitung.
//

import Foundation

/// Technik-Anleitung zu einer Übung: zwei Fotos (Start und Endposition) plus Hinweise.
/// Fotos: free-exercise-db (github.com/yuhonas/free-exercise-db), gemeinfrei (Unlicense).
struct ExerciseGuide {
    let slug: String
    /// Beschriftung der beiden Fotos, z. B. Start / Endposition.
    let labels: (de: [String], en: [String])
    let cues: [(de: String, en: String)]
    let mistakes: [(de: String, en: String)]

    var startImage: String { "ex-\(slug)-\(startIndex)" }
    var endImage: String { "ex-\(slug)-\(1 - startIndex)" }

    /// Bei manchen Übungen zeigt Foto 1 die Startposition.
    private var startIndex: Int { ["butterfly", "rdl"].contains(slug) ? 1 : 0 }

    var startLabel: String { L(labels.de[0], labels.en[0]) }
    var endLabel: String { L(labels.de[1], labels.en[1]) }

    /// Anleitung zum gespeicherten (deutschen) Übungsnamen. Eigene Übungen haben keine.
    static func forExercise(_ name: String) -> ExerciseGuide? {
        all[name]
    }

    private static let standard = (de: ["Start", "Endposition"], en: ["Start", "End position"])

    private static func g(_ slug: String, labels: (de: [String], en: [String]) = standard, cues: [(String, String)], mistakes: [(String, String)]) -> ExerciseGuide {
        ExerciseGuide(slug: slug, labels: labels,
                      cues: cues.map { (de: $0.0, en: $0.1) },
                      mistakes: mistakes.map { (de: $0.0, en: $0.1) })
    }

    static let all: [String: ExerciseGuide] = [
        "Bankdrücken": g("bankdruecken", cues: [
            ("Schulterblätter zusammen und nach unten ziehen, leichtes Hohlkreuz", "Pull shoulder blades back and down, slight arch"),
            ("Füße fest am Boden, Po bleibt auf der Bank", "Feet planted, glutes stay on the bench"),
            ("Stange kontrolliert zur unteren Brust ablassen", "Lower the bar under control to your lower chest"),
            ("Ellbogen etwa 45–70° vom Körper, nicht ganz ausgestellt", "Elbows about 45–70° from your body, not flared")
        ], mistakes: [
            ("Stange auf der Brust abfedern lassen", "Bouncing the bar off your chest"),
            ("Po hebt von der Bank ab", "Lifting your glutes off the bench"),
            ("Ellbogen 90° zur Seite: belastet die Schulter", "Elbows flared to 90°: stresses the shoulder")
        ]),
        "Schrägbankdrücken": g("schraegbank", cues: [
            ("Bank auf etwa 30° stellen", "Set the bench to about 30°"),
            ("Kurzhanteln seitlich der oberen Brust ablassen", "Lower the dumbbells beside your upper chest"),
            ("Oben leicht zusammenführen, nicht zusammenschlagen", "Bring them together at the top without clanking"),
            ("Schulterblätter bleiben fest auf der Bank", "Keep your shoulder blades pinned to the bench")
        ], mistakes: [
            ("Bank zu steil: dann trainiert vor allem die Schulter", "Bench too steep: it turns into a shoulder press"),
            ("Hanteln fallen unkontrolliert nach außen", "Dumbbells drifting out of control"),
            ("Ellbogen ganz durchstrecken und Spannung verlieren", "Locking out and losing tension")
        ]),
        "Butterfly": g("butterfly", cues: [
            ("Sitz so einstellen, dass die Griffe auf Brusthöhe sind", "Set the seat so the handles are at chest height"),
            ("Ellbogen leicht gebeugt und fixiert", "Keep a slight, fixed bend in the elbows"),
            ("Bewegung kommt aus der Schulter, wie eine Umarmung", "Move from the shoulder, like a hug"),
            ("Vorne kurz halten und die Brust anspannen", "Pause in front and squeeze your chest")
        ], mistakes: [
            ("Arme beugen und strecken: wird dann zum Drücken", "Bending and straightening the arms: it becomes a press"),
            ("Zu weit nach hinten öffnen: Stress für die Schulter", "Opening too far back: stresses the shoulder"),
            ("Mit Schwung arbeiten", "Using momentum")
        ]),
        "Dips": g("dips", cues: [
            ("Oberkörper leicht nach vorne lehnen für mehr Brust", "Lean slightly forward to target the chest"),
            ("Ellbogen nach hinten, nicht weit nach außen", "Elbows go back, not far out"),
            ("Runter bis die Oberarme etwa waagerecht sind", "Lower until your upper arms are about level"),
            ("Schultern weg von den Ohren halten", "Keep your shoulders away from your ears")
        ], mistakes: [
            ("Zu tief ablassen: Druck auf die vordere Schulter", "Going too deep: strains the front of the shoulder"),
            ("Schultern ziehen hoch Richtung Ohren", "Shrugging toward your ears"),
            ("Mit den Beinen Schwung holen", "Kicking with your legs")
        ]),
        "Klimmzüge": g("klimmzuege", cues: [
            ("Griff etwas breiter als schulterbreit", "Grip slightly wider than shoulder width"),
            ("Erst die Schulterblätter nach unten ziehen, dann die Arme", "Pull your shoulder blades down first, then your arms"),
            ("Ellbogen Richtung Hüfte ziehen, Brust zur Stange", "Drive elbows toward your hips, chest to the bar"),
            ("Unten die Arme fast ganz strecken", "Almost fully straighten your arms at the bottom")
        ], mistakes: [
            ("Halbe Wiederholungen ohne Streckung", "Half reps without full extension"),
            ("Mit den Beinen kippen und Schwung holen", "Kipping with your legs"),
            ("Kinn nach vorne strecken statt hochzuziehen", "Reaching with your chin instead of pulling up")
        ]),
        "Langhantelrudern": g("langhantelrudern", cues: [
            ("Hüfte nach hinten schieben, Rücken gerade, etwa 45° vorgebeugt", "Push hips back, flat back, bent over about 45°"),
            ("Knie leicht gebeugt", "Knees slightly bent"),
            ("Stange zum unteren Bauch ziehen, Ellbogen nah am Körper", "Row the bar to your lower stomach, elbows close"),
            ("Oben die Schulterblätter zusammenziehen", "Squeeze your shoulder blades at the top")
        ], mistakes: [
            ("Runder Rücken", "Rounded back"),
            ("Oberkörper richtet sich beim Ziehen auf", "Standing up while rowing"),
            ("Zur Brust ziehen statt zum Bauch", "Rowing to the chest instead of the stomach")
        ]),
        "Latzug": g("latzug", cues: [
            ("Oberschenkel fest unter das Polster", "Lock your thighs under the pad"),
            ("Leicht nach hinten lehnen, Brust raus", "Lean back slightly, chest up"),
            ("Stange zur oberen Brust ziehen, Ellbogen nach unten und hinten", "Pull to your upper chest, elbows down and back"),
            ("Oben die Arme lang werden lassen", "Let your arms get long at the top")
        ], mistakes: [
            ("Stange hinter den Kopf ziehen", "Pulling behind your head"),
            ("Weit nach hinten kippen und mit Schwung ziehen", "Leaning far back and swinging"),
            ("Nur mit den Armen ziehen", "Pulling only with your arms")
        ]),
        "T-Bar-Rudern": g("tbarrudern", cues: [
            ("Rücken gerade, Brust raus, Bauch fest", "Back straight, chest up, brace your core"),
            ("Griffe zur unteren Brust ziehen", "Pull the handles to your lower chest"),
            ("Oben die Schulterblätter zusammenziehen", "Squeeze your shoulder blades at the top"),
            ("Kontrolliert ablassen, Arme strecken", "Lower under control until your arms are straight")
        ], mistakes: [
            ("Schwung aus Hüfte oder Beinen", "Using momentum from your hips or legs"),
            ("Runder Rücken", "Rounding your back"),
            ("Schultern ziehen zu den Ohren", "Shrugging toward your ears")
        ]),
        "Face Pulls": g("facepulls", cues: [
            ("Seilzug etwa auf Stirnhöhe einstellen", "Set the cable at about forehead height"),
            ("Zum Gesicht ziehen, Hände auseinander, Ellbogen hoch", "Pull to your face, hands apart, elbows high"),
            ("Am Ende Daumen nach hinten drehen", "Rotate your thumbs back at the end"),
            ("Leichtes Gewicht, sauber und langsam", "Light weight, clean and slow")
        ], mistakes: [
            ("Zu schwer, dann ziehen nur die Arme", "Too heavy, so only your arms work"),
            ("Ellbogen fallen nach unten", "Elbows dropping"),
            ("Oberkörper lehnt sich weit zurück", "Leaning far back")
        ]),
        "Kniebeuge": g("kniebeuge", cues: [
            ("Füße schulterbreit, Fußspitzen leicht nach außen", "Feet shoulder width, toes slightly out"),
            ("Hüfte nach hinten und unten, Knie folgen den Fußspitzen", "Hips back and down, knees track over toes"),
            ("Mindestens bis die Oberschenkel waagerecht sind", "Go at least until your thighs are parallel"),
            ("Rücken gerade, Brust bleibt oben, Fersen am Boden", "Flat back, chest up, heels down")
        ], mistakes: [
            ("Knie fallen nach innen", "Knees caving in"),
            ("Fersen heben ab", "Heels lifting"),
            ("Runder unterer Rücken am tiefsten Punkt", "Lower back rounding at the bottom")
        ]),
        "Beinpresse": g("beinpresse", cues: [
            ("Füße schulterbreit mittig auf der Platte", "Feet shoulder width, centered on the platform"),
            ("Rücken und Po bleiben fest am Polster", "Back and glutes stay on the pad"),
            ("Runter bis die Knie etwa 90° gebeugt sind", "Lower until your knees are bent about 90°"),
            ("Oben die Knie nicht ganz durchdrücken", "Don't lock your knees at the top")
        ], mistakes: [
            ("Po hebt sich unten vom Sitz", "Glutes lifting off the seat at the bottom"),
            ("Knie oben durchstrecken und einrasten", "Locking out your knees"),
            ("Knie fallen nach innen", "Knees caving in")
        ]),
        "Rumänisches Kreuzheben": g("rdl", cues: [
            ("Knie leicht gebeugt und dann fixiert", "Slight bend in the knees, then keep it"),
            ("Hüfte weit nach hinten schieben, Rücken gerade", "Push your hips far back, flat back"),
            ("Stange gleitet nah an den Beinen nach unten", "Slide the bar down close to your legs"),
            ("Runter bis du die Dehnung hinten im Oberschenkel spürst", "Lower until you feel the stretch in your hamstrings")
        ], mistakes: [
            ("Runder Rücken", "Rounded back"),
            ("Knie zu stark beugen: wird zur Kniebeuge", "Bending the knees too much: it becomes a squat"),
            ("Stange weit weg vom Körper", "Bar drifting away from your body")
        ]),
        "Kreuzheben": g("kreuzheben", cues: [
            ("Stange über der Fußmitte, Schienbeine fast an der Stange", "Bar over mid-foot, shins close to the bar"),
            ("Rücken gerade, Brust raus, Spannung aufbauen", "Flat back, chest up, build tension"),
            ("Mit den Beinen den Boden wegdrücken, Stange am Körper", "Push the floor away, keep the bar close"),
            ("Oben Hüfte strecken, nicht nach hinten lehnen", "Lock out your hips, don't lean back")
        ], mistakes: [
            ("Runder Rücken beim Anheben", "Rounding your back on the pull"),
            ("Hüfte schießt zuerst hoch", "Hips shooting up first"),
            ("Stange entfernt sich vom Körper", "Bar drifting away from your body")
        ]),
        "Wadenheben": g("wadenheben", cues: [
            ("Fußballen auf der Kante, Ferse frei", "Balls of your feet on the edge, heels free"),
            ("Unten die Ferse tief absenken und dehnen", "Drop your heels low and stretch at the bottom"),
            ("Hoch auf die Zehenspitzen, oben kurz halten", "Rise onto your toes, pause at the top"),
            ("Knie gestreckt, aber nicht eingerastet", "Knees straight but not locked")
        ], mistakes: [
            ("Kleine, schnelle Wippbewegungen", "Small, bouncy reps"),
            ("Mit den Knien mitfedern", "Bouncing with your knees"),
            ("Oben nicht ganz hochkommen", "Not rising all the way")
        ]),
        "Beinbeuger": g("beinbeuger", cues: [
            ("Knie knapp hinter der Polsterkante, Polster über der Ferse", "Knees just past the pad edge, roller above your heels"),
            ("Hüfte fest aufs Polster drücken, Griffe halten", "Press your hips into the pad and hold the handles"),
            ("Fersen Richtung Po ziehen, oben kurz halten", "Curl your heels toward your glutes, pause at the top"),
            ("Langsam ablassen, unten fast ganz strecken", "Lower slowly and almost fully straighten at the bottom")
        ], mistakes: [
            ("Hüfte hebt vom Polster ab", "Hips lifting off the pad"),
            ("Gewicht unten fallen lassen", "Letting the weight drop at the bottom"),
            ("Mit Schwung statt mit den Beinbeugern ziehen", "Using momentum instead of your hamstrings")
        ]),
        "Beinstrecker": g("beinstrecker", cues: [
            ("Knie auf Höhe der Drehachse, Polster vorne über dem Knöchel", "Knees in line with the pivot, roller just above your ankles"),
            ("Rücken an die Lehne, Griffe festhalten", "Back against the pad, hold the handles"),
            ("Strecken bis fast gerade, oben kurz anspannen", "Extend until almost straight, squeeze at the top"),
            ("Langsam ablassen", "Lower slowly")
        ], mistakes: [
            ("Gewicht mit Schwung hochtreten", "Kicking the weight up"),
            ("Po hebt vom Sitz ab", "Lifting your glutes off the seat"),
            ("Unten das Gewicht abstellen", "Resting the weight at the bottom")
        ]),
        "Schulterdrücken": g("schulterdruecken", cues: [
            ("Rücken an der Lehne, Bauch fest", "Back against the pad, brace your core"),
            ("Start: Hanteln auf Schulterhöhe, Unterarme senkrecht", "Start with dumbbells at shoulder height, forearms vertical"),
            ("Nach oben drücken, bis die Arme fast gestreckt sind", "Press up until your arms are almost straight"),
            ("Kontrolliert zurück auf Schulterhöhe", "Lower under control to shoulder height")
        ], mistakes: [
            ("Hohlkreuz beim Drücken", "Arching your lower back"),
            ("Hanteln oben zusammenschlagen", "Clanking the dumbbells at the top"),
            ("Nicht tief genug ablassen", "Not lowering far enough")
        ]),
        "Scottcurls": g("scottcurls", cues: [
            ("Oberarme ganz aufs Polster, Achseln an die Kante", "Upper arms flat on the pad, armpits at the edge"),
            ("Stange im Unterhandgriff, schulterbreit", "Underhand grip, shoulder width"),
            ("Hoch bis kurz vor senkrecht, Bizeps fest anspannen", "Curl up to just short of vertical and squeeze"),
            ("Langsam ablassen, unten fast ganz strecken", "Lower slowly and almost fully straighten")
        ], mistakes: [
            ("Ellbogen heben vom Polster ab", "Elbows lifting off the pad"),
            ("Unten fallen lassen und abfedern", "Dropping and bouncing at the bottom"),
            ("Oberkörper zieht mit", "Pulling with your upper body")
        ]),
        "Hammercurls": g("hammercurls", cues: [
            ("Hanteln im neutralen Griff, Daumen zeigen nach vorne", "Neutral grip, thumbs pointing forward"),
            ("Ellbogen bleiben seitlich am Körper", "Keep your elbows at your sides"),
            ("Hoch bis Schulterhöhe, Griff bleibt neutral", "Curl to shoulder height, grip stays neutral"),
            ("Kontrolliert ablassen", "Lower under control")
        ], mistakes: [
            ("Schwung aus dem Rücken", "Swinging with your back"),
            ("Ellbogen wandern nach vorne", "Elbows drifting forward"),
            ("Handgelenke knicken ab", "Bending your wrists")
        ]),
        "Seitheben": g("seitheben", cues: [
            ("Leichtes Gewicht, Ellbogen minimal gebeugt", "Light weight, elbows slightly bent"),
            ("Arme seitlich bis Schulterhöhe heben", "Raise your arms out to shoulder height"),
            ("Ellbogen führt, Hände nicht höher als Ellbogen", "Lead with the elbows, hands no higher than elbows"),
            ("Langsam absenken, Spannung halten", "Lower slowly, keep tension")
        ], mistakes: [
            ("Mit Schwung aus dem Oberkörper", "Swinging with your torso"),
            ("Schultern ziehen zu den Ohren hoch", "Shrugging toward your ears"),
            ("Über Schulterhöhe heben", "Raising above shoulder height")
        ]),
        "Bizepscurls": g("bizepscurls", cues: [
            ("Ellbogen bleiben seitlich am Körper", "Keep your elbows at your sides"),
            ("Handflächen zeigen nach vorne", "Palms face forward"),
            ("Oben kurz anspannen", "Squeeze at the top"),
            ("Langsam und vollständig absenken", "Lower slowly and fully")
        ], mistakes: [
            ("Oberkörper schwingt mit", "Swinging your torso"),
            ("Ellbogen wandern nach vorne", "Elbows drifting forward"),
            ("Nur halbe Bewegung", "Half reps")
        ]),
        "Trizepsdrücken": g("trizepsdruecken", cues: [
            ("Ellbogen fest an der Seite fixieren", "Pin your elbows to your sides"),
            ("Nur die Unterarme bewegen sich", "Only your forearms move"),
            ("Unten die Arme komplett strecken", "Fully straighten your arms at the bottom"),
            ("Oberkörper leicht nach vorne, stabil", "Lean slightly forward and stay stable")
        ], mistakes: [
            ("Ellbogen wandern nach vorne und hinten", "Elbows moving back and forth"),
            ("Mit dem Oberkörper nach unten drücken", "Pushing down with your body"),
            ("Zu schwer, dann fehlt die volle Streckung", "Too heavy to fully straighten")
        ]),
        "Trizepsstrecken über Kopf": g("trizepsueberkopf", cues: [
            ("Rücken zum Kabelzug, Seil hinter dem Kopf", "Back to the cable, rope behind your head"),
            ("Oberarme neben dem Kopf, zeigen nach vorne oben", "Upper arms beside your head, pointing forward and up"),
            ("Nur die Unterarme strecken, oben kurz halten", "Extend only your forearms, pause at the top"),
            ("Unten tief dehnen, Bauch fest", "Get a deep stretch at the bottom, brace your core")
        ], mistakes: [
            ("Ellbogen gehen weit auseinander", "Elbows flaring wide"),
            ("Hohlkreuz statt fester Bauch", "Arching your lower back"),
            ("Oberarme bewegen sich mit", "Moving your upper arms")
        ]),
        "Plank": g("plank", labels: (de: ["Aufbauen", "Halten"], en: ["Set up", "Hold"]), cues: [
            ("Ellbogen unter den Schultern", "Elbows under your shoulders"),
            ("Körper bildet eine gerade Linie von Kopf bis Ferse", "Straight line from head to heels"),
            ("Bauch und Po anspannen", "Brace your abs and glutes"),
            ("Ruhig weiteratmen", "Keep breathing calmly")
        ], mistakes: [
            ("Hüfte hängt durch", "Hips sagging"),
            ("Po zu hoch", "Hips too high"),
            ("Kopf hängt nach unten", "Head dropping")
        ]),
        "Kabel-Crunches": g("kabelcrunch", cues: [
            ("Kniend vor dem Kabelzug, Seil neben dem Kopf halten", "Kneel facing the cable, hold the rope beside your head"),
            ("Hüfte bleibt ruhig, nur der Oberkörper rollt ein", "Keep your hips still, only your torso curls down"),
            ("Rippen Richtung Becken ziehen, Ellbogen zu den Knien", "Pull your ribs toward your pelvis, elbows toward your knees"),
            ("Kontrolliert zurück, bis der Bauch gedehnt ist", "Return under control until your abs are stretched")
        ], mistakes: [
            ("Mit den Armen ziehen statt mit dem Bauch", "Pulling with your arms instead of your abs"),
            ("Po setzt sich auf die Fersen: dann arbeitet die Hüfte", "Sitting back onto your heels: your hips do the work"),
            ("Rücken bleibt gerade und rollt nicht ein", "Keeping your back flat instead of curling")
        ])
    ]
}
