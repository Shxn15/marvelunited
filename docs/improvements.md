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
