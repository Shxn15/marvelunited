# Verbesserungsliste

Gesammelte offene Punkte. Erledigtes streichen oder entfernen.

## Erst anfangen, wenn der Projektinhaber es sagt

- **Online absichern:** den Netzwerkcode (`scripts/net`) gezielt prüfen, zum Beispiel auf kaputte oder übergroße Nachrichten von Mitspielern und viele Verbindungen auf einmal. Die Leitung zwischen den PCs ist nicht verschlüsselt.
- **Online mit zwei echten PCs ausprobieren**, im selben WLAN und über das Internet. Dafür eine EXE bauen lassen (Actions → Windows Build).
- **Online-Partien speichern:** geht bisher nicht.
- **Angriffe wuchtiger machen**, in dieser Reihenfolge, als WIP-Schalter mit Reglern im Studio-Profil. Die Regeln bleiben unberührt.
  1. **Trefferpaket:**
     - Hiebspur hinter der schlagenden Figur (das Lichtband der fliegenden Marker, `light_trail.gd`, wiederverwenden).
     - Trefferstärke nach Schaden staffeln: Stopp beim Aufprall (heute immer 0,045 s, Ziel etwa 0,04 bis 0,12 s), Wackeln der Kamera in Schlagrichtung, Rückstoß und ein kurzes, fast weißes Aufblitzen der Figur.
     - Holo-Staub, wenn Figuren landen.
  2. **Angriffsstil pro Held** in den Heldendaten, zum Beispiel drei Krallenspuren für Wolverine, Schildbogen für Captain America, Blitz für Thor, Netz für Spider-Man.
  3. **Räumliche Funken**, die in Schlagrichtung fliegen und vom Tisch abprallen.
  - Empfehlung: kein dauerhaft starkes Wackeln und kein zusätzlicher Rauch, das nervt bei vielen Angriffen pro Zug und verdeckt Karten.
  - **Zum Abschluss Pflicht: ein Vorher/Nachher-Vergleich für den Projektinhaber.** Dieselben Angriffe (kleiner Treffer, großer Treffer, Landung) alt und neu nebeneinander. Die Vorher-Aufnahmen vor der ersten Änderung machen.
- **Bug: weiße Leuchtbalken mit schwarzem Strich bei den Avataren.** Kommt immer wieder kurz vor, laut Projektinhaber an mehreren Orten (gemeldet mit Bild: Cyclops vor dem roten Gegner, der Balken läuft waagerecht hinter dem Kopf).
  - **Vermutung aus dem Code, noch nicht nachgestellt:** Der Strich liegt dort, wo der Lichtkegel des Projektors oben endet. `scripts/view/stage/stage_cone.gdshader` rechnet `pow(1.0 - up, 1.7)`. An der Kante kann `1.0 - up` durch die Kantenglättung knapp unter 0 rutschen, das Ergebnis ist keine Zahl, und das Leuchten macht daraus einen weißen Balken. Ob es passiert, hängt von Fenstergröße und Stellung der Figur ab.
  - **Dieselbe Bühne** steht hinter Hauptmenü, Auswahl und Galerie (`MenuStage`, `StageFigure`). Die Online-Lobby hat einen eigenen Lichtstrahl mit derselben Rechnung: `scripts/view/online/lobby_beam.gdshader`.
  - **Auch prüfen:** alle übrigen `pow()` und `sqrt()` in den Shadern, zum Beispiel in `playmat.gdshader` (`pow((age-0.68)*9.0,2.0)` mit negativer Zahl, `pow(1.0-v.y,3.0)`).
  - **Lösung:** die Zahl vorher mit `max(0.0, ...)` begrenzen. Vorher den Fehler im Bild nachstellen, danach an allen Orten nachsehen. Eine Prüfung in `tools/check_code.py` soll verhindern, dass so etwas wieder hineinkommt.
- **Bug: in der Heldenauswahl verschwindet der linke Avatar.** Fährt die Maus in der Leiste unten von links nach rechts, fehlt der eben verlassene Held links daneben kurz ganz (gemeldet mit Bild: Lücke links neben Deadpool).
  - **Ursache im Code:** `_draw()` in `scripts/view/selection/face_grid.gd`. Der verlassene Avatar schrumpft noch und wird zuerst als „zuletzt zu zeichnen“ gemerkt (`last`). Kommt danach rechts der neue, leuchtende, überschreibt er `last`, und der linke wird in diesen Bildern nie gezeichnet (rund 0,1 s). Von rechts nach links passiert es nicht, weil der leuchtende dann zuerst dran ist.
  - **Lösung:** immer alle Avatare zeichnen und nur den leuchtenden ans Ende stellen. Dazu ein Test, der in beide Richtungen wechselt und prüft, dass keiner fehlt. Das große Auswahlbrett und die Plätze benutzen dasselbe Bauteil und sind mit zu prüfen.
