# Balance-Messung

Gemessen am 18.12.2026 mit Godot 4.3 headless, Regelstand `ad2519e`, mit
`tests/balance_report.gd`. Beide Bots spielen je Schurke dieselben Startwerte und Teams
(2–4 Helden, reihum aus der Heldenliste). „Einfach“ ist `tests/bot.gd` (auch für die
Replay-Prüfung, Auswahlfragen zufällig), „Planer“ ist `scripts/core/bot_planner.gd` (plant
Karte, Aktionen und Auswahlfragen bis zum Ende des eigenen Zugs). Spalte „Storyline“ =
mittlere Zahl der Storyline-Karten bei Spielende. Neu messen:

```
godot --headless --path . --script res://tests/balance_report.gd -- 20 normal
godot --headless --path . --script res://tests/balance_report.gd -- 10 solo
godot --headless --path . --script res://tests/balance_report.gd -- 10 gauntlet
```

## Messwerte

### Normales Spiel · 20 Partien je Schurke und Bot

| Schurke | Einfach | Planer | Storyline E/P | häufigste Niederlage (Planer) |
|---|---|---|---|---|
| baron_zemo | 35% | 80% | 35 / 28 | Baron Zemo muss eine Masterplan-Karte ziehen, ab (3) |
| black_dwarf | 15% | 35% | 34 / 31 | Black Dwarf muss eine Masterplan-Karte ziehen, a (13) |
| bullseye | 10% | 10% | 22 / 23 | Die Gruppe hat 2 K.O.-Marker. (4) |
| carnage | 10% | 25% | 21 / 20 | Carnage hat seinen Plan vollendet (Brut-Leiste v (15) |
| corvus_glaive | 15% | 30% | 17 / 20 | Die Gruppe hat 2 K.O.-Marker. (6) |
| doctor_octopus | 55% | 90% | 26 / 23 | Doctor Octopus hat seinen Plan vollendet (Zerstö (2) |
| dormammu | 10% | 20% | 26 / 25 | Dormammu hat seinen Plan vollendet (Ritual-Leist (16) |
| ebony_maw | 30% | 50% | 32 / 29 | Ebony Maw muss eine Masterplan-Karte ziehen, abe (10) |
| electro | 5% | 0% | 19 / 18 | Electro hat an allen Orten Krisen ausgelöst. (20) |
| green_goblin | 0% | 5% | 16 / 17 | Green Goblin bedroht alle Orte. (19) |
| hela | 5% | 5% | 23 / 33 | Hela muss eine Masterplan-Karte ziehen, aber das (11) |
| kang | 5% | 20% | 29 / 29 | Kang muss eine Masterplan-Karte ziehen, aber das (16) |
| killmonger | 45% | 80% | 32 / 29 | Killmonger kontrolliert vier Orte mit je mindest (3) |
| kingpin | 0% | 10% | 29 / 30 | Kingpin hat alle sechs Pläne abgelegt. (17) |
| kraven | 5% | 20% | 20 / 21 | Kraven hat alle Helden gleichzeitig K.O. geschla (15) |
| loki | 25% | 45% | 32 / 28 | Loki muss eine Masterplan-Karte ziehen, aber das (11) |
| modok | 5% | 15% | 14 / 15 | Alle Heldenkarten in der Storyline sind verdeckt (17) |
| mysterio | 10% | 55% | 28 / 26 | Mysterio muss eine Masterplan-Karte ziehen, aber (9) |
| proxima_midnight | 0% | 60% | 22 / 23 | Proxima Midnight hat seinen Plan vollendet (Slau (8) |
| red_skull | 5% | 35% | 23 / 22 | Red Skull hat seinen Plan vollendet (Furcht-Leis (13) |
| rhino | 0% | 0% | 33 / 34 | Rhino muss eine Masterplan-Karte ziehen, aber da (20) |
| ronan | 15% | 50% | 20 / 20 | Die Gruppe hat 4 K.O.-Marker. (10) |
| sandman | 0% | 0% | 32 / 31 | Sandman muss eine Masterplan-Karte ziehen, aber  (10) |
| scarlet_witch_villain | 5% | 20% | 25 / 22 | Alle Darkhold-Seiten wurden beseitigt. (15) |
| sinister_six | 0% | 0% | 36 / 38 | Sinister Six muss eine Masterplan-Karte ziehen,  (20) |
| taskmaster | 0% | 5% | 38 / 37 | Taskmaster muss eine Masterplan-Karte ziehen, ab (13) |
| thanos | 0% | 5% | 12 / 13 | Thanos hat 3 Helden ausgeschaltet. (7) |
| ultron | 25% | 55% | 23 / 23 | Alle Orte sind vollständig belegt. (9) |
| venom | 30% | 55% | 28 / 27 | Venom hat alle Helden ausgeschaltet. (7) |
| vulture | 0% | 5% | 15 / 14 | Vulture hat seinen Plan vollendet (Beute-Leiste  (19) |

Gesamt: einfach 12%, Planer 29% · 600 Partien je Bot · 872 s

### S.H.I.E.L.D.-Solo · 10 Partien je Schurke und Bot

| Schurke | Einfach | Planer | Storyline E/P | häufigste Niederlage (Planer) |
|---|---|---|---|---|
| baron_zemo | 0% | 0% | 11 / 8 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (10) |
| black_dwarf | 10% | 10% | 13 / 13 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (9) |
| bullseye | 0% | 10% | 14 / 16 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (8) |
| carnage | 10% | 10% | 17 / 16 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (6) |
| corvus_glaive | 0% | 10% | 8 / 10 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (9) |
| doctor_octopus | 0% | 0% | 15 / 13 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (10) |
| dormammu | 0% | 20% | 23 / 22 | Dormammu hat seinen Plan vollendet (Ritual-Leist (4) |
| ebony_maw | 20% | 10% | 23 / 22 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (6) |
| electro | 0% | 0% | 9 / 12 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (8) |
| green_goblin | 0% | 0% | 10 / 10 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (8) |
| hela | 0% | 0% | 10 / 15 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (9) |
| kang | 0% | 0% | 8 / 13 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (10) |
| killmonger | 0% | 20% | 13 / 15 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (7) |
| kingpin | 0% | 0% | 10 / 12 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (9) |
| kraven | 0% | 0% | 10 / 10 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (10) |
| loki | 0% | 10% | 12 / 13 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (9) |
| modok | 30% | 30% | 15 / 14 | Alle Heldenkarten in der Storyline sind verdeckt (7) |
| mysterio | 0% | 50% | 28 / 25 | Mysterio muss eine Masterplan-Karte ziehen, aber (5) |
| proxima_midnight | 0% | 50% | 23 / 22 | Proxima Midnight hat seinen Plan vollendet (Slau (3) |
| red_skull | 0% | 10% | 17 / 18 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (5) |
| rhino | 0% | 0% | 19 / 16 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (10) |
| ronan | 0% | 0% | 8 / 8 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (10) |
| sandman | 0% | 0% | 18 / 18 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (8) |
| scarlet_witch_villain | 0% | 10% | 14 / 13 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (9) |
| sinister_six | 0% | 0% | 13 / 13 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (10) |
| taskmaster | 0% | 10% | 34 / 36 | Taskmaster muss eine Masterplan-Karte ziehen, ab (8) |
| thanos | 0% | 0% | 6 / 7 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (10) |
| ultron | 0% | 20% | 18 / 20 | Alle Orte sind vollständig belegt. (4) |
| venom | 10% | 10% | 10 / 9 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (9) |
| vulture | 0% | 10% | 16 / 16 | Vulture hat seinen Plan vollendet (Beute-Leiste  (7) |

Gesamt: einfach 2%, Planer 10% · 300 Partien je Bot · 264 s

### Infinity Gauntlet, erste Partie gegen jeden Gegner · 10 Partien je Schurke und Bot

| Schurke | Einfach | Planer | Storyline E/P | häufigste Niederlage (Planer) |
|---|---|---|---|---|
| baron_zemo | 60% | 80% | 34 / 30 | Held beginnt den Zug ohne Karten in Hand und Dec (1) |
| black_dwarf | 10% | 30% | 32 / 33 | Black Dwarf muss eine Masterplan-Karte ziehen, a (7) |
| bullseye | 10% | 30% | 24 / 22 | Die Gruppe hat 3 K.O.-Marker. (2) |
| carnage | 10% | 20% | 19 / 20 | Carnage hat seinen Plan vollendet (Brut-Leiste v (8) |
| corvus_glaive | 0% | 30% | 14 / 18 | Die Gruppe hat 2 K.O.-Marker. (3) |
| doctor_octopus | 60% | 90% | 25 / 25 | Doctor Octopus hat seinen Plan vollendet (Zerstö (1) |
| dormammu | 0% | 40% | 23 / 26 | Dormammu hat seinen Plan vollendet (Ritual-Leist (6) |
| ebony_maw | 20% | 60% | 32 / 27 | Ebony Maw muss eine Masterplan-Karte ziehen, abe (4) |
| electro | 0% | 0% | 21 / 21 | Electro hat an allen Orten Krisen ausgelöst. (10) |
| green_goblin | 0% | 0% | 18 / 17 | Green Goblin bedroht alle Orte. (10) |
| hela | 10% | 20% | 25 / 25 | Alle Helden sind gleichzeitig K.O. (6) |
| kang | 0% | 30% | 29 / 30 | Kang muss eine Masterplan-Karte ziehen, aber das (7) |
| killmonger | 50% | 70% | 35 / 31 | Held beginnt den Zug ohne Karten in Hand und Dec (2) |
| kingpin | 0% | 10% | 26 / 28 | Kingpin hat alle sechs Pläne abgelegt. (8) |
| kraven | 0% | 20% | 18 / 20 | Kraven hat alle Helden gleichzeitig K.O. geschla (7) |
| loki | 30% | 40% | 31 / 29 | Loki muss eine Masterplan-Karte ziehen, aber das (6) |
| modok | 20% | 30% | 13 / 16 | Alle Heldenkarten in der Storyline sind verdeckt (7) |
| mysterio | 0% | 30% | 29 / 28 | Mysterio muss eine Masterplan-Karte ziehen, aber (7) |
| proxima_midnight | 10% | 30% | 21 / 22 | Proxima Midnight hat seinen Plan vollendet (Slau (7) |
| red_skull | 10% | 40% | 25 / 25 | Red Skull hat seinen Plan vollendet (Furcht-Leis (6) |
| rhino | 0% | 10% | 34 / 33 | Rhino muss eine Masterplan-Karte ziehen, aber da (7) |
| ronan | 20% | 30% | 16 / 24 | Die Gruppe hat 4 K.O.-Marker. (7) |
| sandman | 0% | 0% | 30 / 31 | Sandman muss eine Masterplan-Karte ziehen, aber  (6) |
| scarlet_witch_villain | 0% | 30% | 24 / 23 | Alle Darkhold-Seiten wurden beseitigt. (6) |
| taskmaster | 0% | 30% | 37 / 33 | Held beginnt den Zug ohne Karten in Hand und Dec (4) |
| ultron | 10% | 40% | 23 / 23 | Alle Orte sind vollständig belegt. (5) |
| venom | 0% | 70% | 28 / 26 | Venom hat alle Helden ausgeschaltet. (2) |
| vulture | 10% | 10% | 16 / 17 | Vulture hat seinen Plan vollendet (Beute-Leiste  (9) |

Gesamt: einfach 12%, Planer 32% · 280 Partien je Bot · 486 s

Frühere Messung (Planer mit zufälligen Auswahlfragen, Stand `5c87392`): normal 25 %,
Solo 9 %, Gauntlet 30 %.

## Einordnung (Schätzung, keine Messung)

- Bei 10–20 Partien je Zelle schwankt eine Quote um etwa ±10–20 Prozentpunkte. Nur große
  Abstände sind aussagekräftig.
- Die Bots spielen schwächer als Menschen: der Planer schaut nie in den Schurkenzug und
  bewertet nur grob. Absolute Siegquoten sind daher Untergrenzen; der Vergleich zwischen
  Schurken ist aussagekräftiger.
- Auffällig leicht (Planer ≥ 70 % im normalen Spiel): Baron Zemo, Doctor Octopus, Killmonger.
- Auffällig schwer (Planer ≤ 5 % im normalen Spiel): Electro, Green Goblin, Hela, Rhino, Sandman, Sinister Six, Taskmaster, Thanos, Vulture. Bei Electro, Green Goblin, Rhino, Sinister Six, Vulture endet
  fast jede Partie über dieselbe Niederlage; dort lohnt ein Abgleich der Datenwerte mit
  den Originalkarten zuerst.
- Im Solomodus enden die meisten Partien, weil der Held K.O. geht. Das spricht eher dafür,
  dass die Bots ihre gemeinsame Hand nicht schützen, als für einen Regelfehler.
