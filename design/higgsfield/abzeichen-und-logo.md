# Higgsfield-Prompts: Abzeichen und Logo

Stand 03.11.2026. Der Higgsfield-Connector in Claude kann nur lesen. Joshi erzeugt die Bilder in Higgsfield,
Claude liest sie danach über den Connector aus (`show_generations`) und baut sie ein.

## Vorgehen

1. **Stil-Test zuerst** (6 Bilder): die drei Test-Abzeichen und die drei Logo-Richtungen unten. Erst wenn der Stil passt, den Rest erzeugen, sonst sind die Credits für 45 Bilder weg.
2. **Pro Familie ein Gold-Master**, dann die anderen Stufen per **Bild-Referenz** aus dem Master ableiten („same badge, only change the material to …“). So bleiben Form und Motiv gleich, nur das Material wechselt.
3. Modell: **Nano Banana Pro**, Seitenverhältnis **1:1**, Auflösung **2k**. Für die Ableitungen den Master als Referenzbild anhängen.
4. Hintergrund immer reines Schwarz. Die App schneidet das Abzeichen auf seine Form zu, deshalb funktioniert es auch im hellen Modus.
5. Keine Zahlen oder Texte im Bild. Stufen-Werte („100 kg“, „25×“) setzt die App selbst darunter, sonst wären sie nicht übersetzbar.

## Lehren aus dem Stil-Test (03.11.2026)

- Format in Higgsfield auf **1:1** stellen, sonst kommt 3:4 (896 × 1200). Modell **Nano Banana Pro**, Nano Banana 2 hielt sich schlechter an „schwarzer Hintergrund“.
- Zwei von fünf Bildern kamen auf Weiß, Angekommen schräg gekippt. Stil-Block deshalb verschärft (ganz schwarz, gerade von vorn).
- Logos: keine eigene App-Kachel zeichnen lassen, iOS schneidet das Icon selbst zu.
- Gefallen: Ewige Flamme Legendär (Holo-Glas mit Glutkern) als Maßstab für alle Abzeichen. Logo A (Glas-Scheibe mit Glutkern) und C (Flamme in der Scheibe) weiterverfolgen, B (Rack-Haken) liest sich als „-o-J“ und fällt raus.

## Stil-Block (vor jeden Abzeichen-Prompt setzen)

```
Premium achievement badge for a dark fitness app, single centered object, perfectly straight-on front view (not tilted, no perspective), the entire canvas is pure black with no white or gray anywhere in the background, subtle 3D bevel and depth, soft studio rim light from top left, pure black background #000000, no text, no letters, no numbers, no extra frame, crisp clean edges, minimal and modern, color accent ember orange #FF6A2E with deep #9E330B, small highlights in teal #2FD3BF only where noted, centered with even margin, square 1:1.
```

## Materialien (letzter Satz des Prompts)

| Stufe | Satz |
|---|---|
| Bronze | `Material: brushed warm bronze with fine circular brush marks.` |
| Silber | `Material: polished chrome silver with clean reflections.` |
| Gold | `Material: rich gold with fine guilloche engraving on the face.` |
| Glut | `Material: dark volcanic basalt with glowing ember-orange cracks, faint inner heat glow.` |
| Legendär | `Material: holographic iridescent glass with rainbow sheen, translucent edges.` |
| Einzel | `Material: deep teal enamel #2FD3BF inlay with satin silver rim.` |
| Event | `Material: frosted ice-blue glass with crisp frost texture.` |

## Abzeichen

Prompt = Stil-Block + Motiv + Material. Bei Ableitungen aus dem Master nur: `Same badge as the reference image, keep shape, motif and lighting identical, only change the material: <Material-Satz>`.

| Familie (App-ID) | Stufen | Motiv |
|---|---|---|
| Kilo-Club (`kilo…`) | Bronze, Silber, Gold, Glut, Legendär | `Badge shape: rounded rectangle plaque. Motif: a barbell seen from the front, loaded with {1–5} weight plates per side; at higher tiers the bar bends slightly under the load.` |
| Strichliste (`train…`) | Bronze, Silber, Gold, Glut, Legendär | `Badge shape: round medallion. Motif: chiseled tally marks, {1, 2, 3, 4, 6} groups of five strokes, neatly arranged.` |
| Ewige Flamme (`streak…`) | Bronze, Silber, Gold, Legendär | `Badge shape: tall arch. Motif: a single stylized flame, {small, medium, large, towering} relative to the arch.` |
| Zurück im Rack (`comeback`) | Glut | `Badge shape: round medallion. Motif: a weight plate rising upward with a soft motion trail beneath it.` |
| Zurückerobert (`regained`) | Gold | `Badge shape: shield. Motif: a simple crown above a short horizontal bar.` |
| Phönix (`phoenix`) | Legendär | `Badge shape: hexagon. Motif: a phoenix rising from embers, wings spread, built from flame shapes.` |
| Jahresringe (`years…`) | Bronze, Silber, Gold, Legendär | `Badge shape: slightly irregular round wood slice. Motif: tree rings, {1, 2, 3, 5} clearly visible growth rings.` |
| Bewegtes Gewicht (`volume…`) | Bronze, Silber, Gold, Glut, Legendär | `Badge shape: hexagon. Motif: a mountain peak, {low hill, mountain, tall mountain, volcano with glowing crater, giant snow-capped massif}.` |
| Rekorde (`records…`) | Bronze, Silber, Gold, Legendär | `Badge shape: round medallion. Motif: a bold lightning bolt, sharper and brighter at higher tiers.` |
| Laufbahn (`cardio…`) | Bronze, Silber, Gold, Legendär | `Badge shape: hexagon. Motif: an oval running track seen from above with lane lines.` |
| Angekommen (`arrived`) | Einzel | `Badge shape: round medallion. Motif: a checkered finish flag on a short pole.` |
| Erster Schritt (`first`) | Einzel | `Badge shape: round medallion. Motif: a single footprint.` |
| Früher Vogel (`earlybird`) | Gold | `Badge shape: rounded rectangle plaque. Motif: a sun rising over a horizon line with short rays.` |
| Gleichgewicht (`balance`) | Einzel | `Badge shape: round medallion. Motif: a balanced scale with two equal pans.` |
| Jahrestag (`anniversary`, versteckt) | Legendär | `Badge shape: hexagon. Motif: a glowing ring with a small star at its top.` |
| Winter Arc (`winterarc`) | Event | `Badge shape: hexagon. Motif: a geometric snowflake.` |

Gesperrte Abzeichen braucht es nicht als eigenes Bild: Die App zeigt sie entsättigt und abgedunkelt.

## Stil-Test (6 Bilder)

1. **Kilo-Club, Gold, 3 Scheiben**: Stil-Block + Kilo-Motiv mit `3 weight plates per side` + Gold-Satz.
2. **Ewige Flamme, Legendär, groß**: Stil-Block + Flammen-Motiv mit `towering` + Legendär-Satz.
3. **Angekommen, Einzel**: Stil-Block + Flaggen-Motiv + Einzel-Satz.
4. **Logo A, Glas-Scheibe mit Glutkern** (Weiterentwicklung des heutigen Icons K2):
   ```
   App icon, 1:1, centered symbol on pure black #000000, no text. A weight plate made of clear liquid glass, seen straight on, with two grip cutouts, and a softly glowing ember-orange core #FF6A2E visible through the glass center. Premium, minimal, Apple iOS 26 icon style, soft reflections, crisp edges, readable at small sizes.
   ```
5. **Logo B, Rack-Haken mit Stange**:
   ```
   App icon, 1:1, centered symbol on pure black #000000, no text. A minimal J-hook of a squat rack in brushed dark metal holding the end of a barbell, the bar end glowing ember orange #FF6A2E, simple bold geometry, Apple iOS 26 icon style, readable at small sizes.
   ```
6. **Logo C, Flamme in der Scheibe**:
   ```
   App icon, 1:1, centered symbol on pure black #000000, no text. A round weight plate in dark glass whose center hole is shaped like a single stylized flame glowing ember orange #FF6A2E to warm gold, minimal, bold, Apple iOS 26 icon style, readable at small sizes.
   ```

Logo bewusst ohne Schriftzug, solange der Name nicht fest ist (Markenrisiko „Rerack“). Fürs App-Icon braucht es danach drei Fassungen in 1024 × 1024 ohne Transparenz: Standard, Dunkel, Getönt (Graustufen). Die baut Claude aus dem gewählten Bild, wie bei K2 (`design/icon/`).

## Einbau (danach, Claude)

- Bilder als 512-px-JPEG in `Assets.xcassets/Badges` (etwa 2 MB für alle), Name = App-ID (`kilo100`, `streak52` …).
- `BadgeArt` zeichnet das Bild, zugeschnitten auf die Form des Motivs; ohne Bild bleibt die heutige Zeichnung als Rückfall.
- Bewegung bleibt Code: Schimmern bei Legendär, Glutpuls bei Glut, Aufploppen in `BadgePopView`. Ein Video pro Abzeichen wäre zu groß für die App.
