# App-Icon (K2 · Glas-Scheibe)

Gewählt am 27.10.2026 (Entwurfsreihe auf dem Design-Canvas, Runde 3, „K2 · Glas-Scheibe pur“).
Eine Hantelscheibe aus Glas mit drei Griffmulden, innen glüht es orange (Ember).

- `AppIcon.svg`, `AppIcon-Dark.svg`, `AppIcon-Tinted.svg`: Quellen, 1024 × 1024, randlos (iOS rundet selbst ab).
- `generate_svg.py`: erzeugt die drei SVGs (`k2_final(p, mode)` mit `any`, `dark`, `tinted`).
- Die fertigen PNGs liegen in `GymApp/Assets.xcassets/AppIcon.appiconset/`: RGB ohne Alphakanal
  (App Store Connect lehnt Icons mit Transparenz ab). Dark und Tinted nutzt iOS ab 18, iOS 17 zeigt immer das Standard-Icon.
- Gerendert mit Chromium (Playwright) und Pillow. Neu erzeugen: SVG im Browser auf 1024 px rendern, Screenshot,
  mit Pillow nach RGB wandeln (Tinted zusätzlich nach Graustufen).
