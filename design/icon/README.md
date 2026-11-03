# App-Icon

## Aktuell: R-Glas-Scheibe (seit 03.11.2026)

Gewählt von Joshi am 03.11.2026 („2C ist sehr gut“). Hantelscheibe aus klarem Glas mit zwei Griffmulden, in der Mitte ein
glühendes R in Ember-Orange, auf OLED-Schwarz. Erzeugt in Higgsfield (Nano Banana, Prompt „Variante 2c“ in
`design/higgsfield/abzeichen-und-logo.md`, Referenzbild Logo A ruhig).

- Quelle: `r-glasscheibe/quelle-higgsfield-2048.png` (2048 × 2048).
- `AppIcon.png` und `AppIcon-Dark.png`: Quelle auf 1024 × 1024 verkleinert, RGB ohne Alphakanal. Gleich, weil das Icon schon dunkel ist.
- `AppIcon-Tinted.png`: Graustufen, Kontrast × 1,25 (iOS färbt die hellen Teile ein).
- Erzeugt mit Pillow (`Image.resize(LANCZOS)`, `ImageOps.grayscale`, `ImageEnhance.Contrast`).
- Bekannt: In sehr kleinen Größen (Einstellungen, Spotlight, ca. 29–40 px) erinnert R im Kreis an das ®-Zeichen.
  Bindet das Icon an den Namen „Rerack“ (Markenrisiko, siehe `CLAUDE.md`).

## Vorher: K2 · Glas-Scheibe (27.10.2026 bis 03.11.2026)

Gewählt am 27.10.2026 (Entwurfsreihe auf dem Design-Canvas, Runde 3, „K2 · Glas-Scheibe pur“).
Eine Hantelscheibe aus Glas mit drei Griffmulden, innen glüht es orange (Ember).

- `AppIcon.svg`, `AppIcon-Dark.svg`, `AppIcon-Tinted.svg`: Quellen, 1024 × 1024, randlos (iOS rundet selbst ab).
- `generate_svg.py`: erzeugt die drei SVGs (`k2_final(p, mode)` mit `any`, `dark`, `tinted`).
- Die fertigen PNGs liegen in `GymApp/Assets.xcassets/AppIcon.appiconset/`: RGB ohne Alphakanal
  (App Store Connect lehnt Icons mit Transparenz ab). Dark und Tinted nutzt iOS ab 18, iOS 17 zeigt immer das Standard-Icon.
- Gerendert mit Chromium (Playwright) und Pillow. Neu erzeugen: SVG im Browser auf 1024 px rendern, Screenshot,
  mit Pillow nach RGB wandeln (Tinted zusätzlich nach Graustufen).
