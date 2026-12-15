# Verbesserungsliste

Gesammelte offene Punkte, grob nach Aufwand sortiert. Erledigtes streichen oder entfernen.

## Oberfläche
1. Abgeschnittene Heldennamen in der Auswahl („Adam Warloc“, „Black Panthe“, „Captain Americ“, „Doctor Strang“, „Scarlet Witc“, „Spider-Man 209“): Schrift bei langen Namen verkleinern oder umbrechen.
2. Knöpfe unten in der Auswahl entzerren: „Fortsetzen“ sitzt halb unter „Statistiken“.
3. Hilfetext unten links in der Auswahl („Rechtsklick: Karten · Stern: Favorit“) größer.
4. Einstellung für Oberflächen- und Schriftgröße unter „Anzeige & Audio“.
5. Spielbare Handkarten hervorheben, damit der nächste Schritt sofort klar ist.
6. Protokoll als Seitenleiste, die das Brett nicht verdeckt.
7. Kleine Texte in der Übersicht (Bedrohungen, Dashboard-Beschriftungen) besser lesbar machen, z. B. kurze deutsche Texte oder Symbole.
8. Leeren Rand links und rechts besser nutzen; Handkarten unten nicht abschneiden.
9. Option für Farbsehschwäche.
10. Geführte erste Partie für neue Spieler.

Alle Änderungen an der Oberfläche verwenden die vorhandenen Grafiken (siehe AGENTS.md).

## Code
1. Zug- und Entscheidungsdaten (`turn`, `pending`) als feste Klassen statt loser Dictionaries.
2. Die 55 Weiterleitungen in `game_controller.gd` abbauen.
3. Anzeige-Schichten zu eigenständigen Bausteinen machen statt nur über Vererbung zu trennen.
4. Zeitabhängigen Animationstest `master_plan_test` robuster machen.

## Größe und Inhalte (vor ~200 neuen Helden und ~100 Schurken)
1. Bilder schlanker importieren (Testmessung: Qualität 0,80 statt 0,94 spart etwa ein Drittel; Optik prüfen).
2. Ab etwa 150 Figuren Basisspiel und Erweiterungen als getrennte Inhaltspakete ausliefern.
3. Git-Historie (~320 MB) wächst mit jedem Bild; große Rohdateien (PSD) außerhalb des Repos ablegen.

## Repository
1. Standard-Branch auf GitHub auf `codex/code-cleanup` umstellen, alte Branches löschen.
2. Repo ist öffentlich, inklusive eingescannter Originalkarten: auf privat stellen prüfen.
