# Balance-Messung

Gemessen am 18.12.2026 mit Godot 4.3 headless, Stand `5c87392`, mit
`tests/balance_report.gd`. Beide Bots spielen je Schurke dieselben Startwerte und Teams
(2–4 Helden, reihum aus der Heldenliste). „Einfach“ ist `tests/bot.gd` (auch für die
Replay-Prüfung), „Planer“ ist `tests/planner_bot.gd`. Spalte „Storyline“ = mittlere Zahl
der Storyline-Karten bei Spielende. Neu messen:

```
godot --headless --path . --script res://tests/balance_report.gd -- 20 normal
godot --headless --path . --script res://tests/balance_report.gd -- 10 solo
godot --headless --path . --script res://tests/balance_report.gd -- 10 gauntlet
```

## Messwerte

### Normales Spiel · 20 Partien je Schurke und Bot

| Schurke | Einfach | Planer | Storyline E/P | häufigste Niederlage (Planer) |
|---|---|---|---|---|
| baron_zemo | 35% | 80% | 35 / 31 | Baron Zemo muss eine Masterplan-Karte ziehen, ab (3) |
| black_dwarf | 15% | 30% | 34 / 31 | Black Dwarf muss eine Masterplan-Karte ziehen, a (14) |
| bullseye | 10% | 15% | 22 / 27 | Die Gruppe hat 2 K.O.-Marker. (5) |
| carnage | 10% | 20% | 21 / 20 | Carnage hat seinen Plan vollendet (Brut-Leiste v (16) |
| corvus_glaive | 15% | 25% | 17 / 19 | Die Gruppe hat 4 K.O.-Marker. (6) |
| doctor_octopus | 55% | 75% | 26 / 23 | Doctor Octopus hat seinen Plan vollendet (Zerstö (5) |
| dormammu | 10% | 30% | 26 / 26 | Dormammu hat seinen Plan vollendet (Ritual-Leist (14) |
| ebony_maw | 30% | 55% | 32 / 29 | Ebony Maw muss eine Masterplan-Karte ziehen, abe (9) |
| electro | 5% | 5% | 19 / 17 | Electro hat an allen Orten Krisen ausgelöst. (19) |
| green_goblin | 0% | 5% | 16 / 16 | Green Goblin bedroht alle Orte. (19) |
| hela | 5% | 5% | 23 / 28 | Alle Helden sind gleichzeitig K.O. (12) |
| kang | 5% | 0% | 29 / 30 | Kang muss eine Masterplan-Karte ziehen, aber das (20) |
| killmonger | 45% | 70% | 32 / 31 | Killmonger kontrolliert vier Orte mit je mindest (2) |
| kingpin | 0% | 15% | 29 / 29 | Kingpin hat alle sechs Pläne abgelegt. (17) |
| kraven | 5% | 25% | 20 / 21 | Kraven hat alle Helden gleichzeitig K.O. geschla (12) |
| loki | 25% | 35% | 32 / 29 | Loki muss eine Masterplan-Karte ziehen, aber das (13) |
| modok | 5% | 5% | 14 / 13 | Alle Heldenkarten in der Storyline sind verdeckt (19) |
| mysterio | 10% | 45% | 28 / 26 | Mysterio muss eine Masterplan-Karte ziehen, aber (11) |
| proxima_midnight | 0% | 25% | 22 / 22 | Proxima Midnight hat seinen Plan vollendet (Slau (15) |
| red_skull | 5% | 40% | 23 / 22 | Red Skull hat seinen Plan vollendet (Furcht-Leis (12) |
| rhino | 0% | 5% | 33 / 33 | Rhino muss eine Masterplan-Karte ziehen, aber da (18) |
| ronan | 15% | 25% | 20 / 19 | Die Gruppe hat 4 K.O.-Marker. (15) |
| sandman | 0% | 5% | 32 / 30 | Sandman hat 20 Leben erreicht. (12) |
| scarlet_witch_villain | 5% | 10% | 25 / 23 | Alle Darkhold-Seiten wurden beseitigt. (15) |
| sinister_six | 0% | 0% | 36 / 37 | Sinister Six muss eine Masterplan-Karte ziehen,  (20) |
| taskmaster | 0% | 15% | 38 / 36 | Taskmaster muss eine Masterplan-Karte ziehen, ab (11) |
| thanos | 0% | 5% | 12 / 12 | Thanos hat 3 Helden ausgeschaltet. (7) |
| ultron | 25% | 40% | 23 / 26 | Alle Orte sind vollständig belegt. (12) |
| venom | 30% | 55% | 28 / 26 | Venom hat alle Helden ausgeschaltet. (6) |
| vulture | 0% | 0% | 15 / 14 | Vulture hat seinen Plan vollendet (Beute-Leiste  (20) |

Gesamt: einfach 12%, Planer 25% · 600 Partien je Bot · 777 s

### S.H.I.E.L.D.-Solo · 10 Partien je Schurke und Bot

| Schurke | Einfach | Planer | Storyline E/P | häufigste Niederlage (Planer) |
|---|---|---|---|---|
| baron_zemo | 0% | 0% | 11 / 10 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (10) |
| black_dwarf | 10% | 0% | 13 / 14 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (10) |
| bullseye | 0% | 0% | 14 / 15 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (9) |
| carnage | 10% | 20% | 17 / 19 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (5) |
| corvus_glaive | 0% | 10% | 8 / 10 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (9) |
| doctor_octopus | 0% | 0% | 15 / 10 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (10) |
| dormammu | 0% | 10% | 23 / 25 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (6) |
| ebony_maw | 20% | 20% | 23 / 21 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (6) |
| electro | 0% | 0% | 9 / 13 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (8) |
| green_goblin | 0% | 0% | 10 / 8 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (9) |
| hela | 0% | 0% | 10 / 12 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (10) |
| kang | 0% | 0% | 8 / 11 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (10) |
| killmonger | 0% | 20% | 13 / 15 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (8) |
| kingpin | 0% | 10% | 10 / 12 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (9) |
| kraven | 0% | 0% | 10 / 9 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (10) |
| loki | 0% | 10% | 12 / 12 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (9) |
| modok | 30% | 30% | 15 / 17 | Alle Heldenkarten in der Storyline sind verdeckt (7) |
| mysterio | 0% | 50% | 28 / 26 | Mysterio muss eine Masterplan-Karte ziehen, aber (5) |
| proxima_midnight | 0% | 20% | 23 / 20 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (5) |
| red_skull | 0% | 0% | 17 / 18 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (8) |
| rhino | 0% | 0% | 19 / 16 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (9) |
| ronan | 0% | 0% | 8 / 8 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (10) |
| sandman | 0% | 0% | 18 / 20 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (8) |
| scarlet_witch_villain | 0% | 0% | 14 / 13 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (10) |
| sinister_six | 0% | 0% | 13 / 13 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (10) |
| taskmaster | 0% | 10% | 34 / 34 | Taskmaster muss eine Masterplan-Karte ziehen, ab (8) |
| thanos | 0% | 0% | 6 / 7 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (10) |
| ultron | 0% | 20% | 18 / 20 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (6) |
| venom | 10% | 30% | 10 / 12 | Held ist K.O. – im S.H.I.E.L.D.-Solomodus endet  (7) |
| vulture | 0% | 10% | 16 / 14 | Vulture hat seinen Plan vollendet (Beute-Leiste  (5) |

Gesamt: einfach 2%, Planer 9% · 300 Partien je Bot · 244 s

### Infinity Gauntlet, erste Partie gegen jeden Gegner · 10 Partien je Schurke und Bot

| Schurke | Einfach | Planer | Storyline E/P | häufigste Niederlage (Planer) |
|---|---|---|---|---|
| baron_zemo | 60% | 100% | 34 / 30 | – |
| black_dwarf | 10% | 20% | 32 / 33 | Black Dwarf muss eine Masterplan-Karte ziehen, a (8) |
| bullseye | 10% | 30% | 24 / 24 | Die Gruppe hat 2 K.O.-Marker. (2) |
| carnage | 10% | 20% | 19 / 21 | Carnage hat seinen Plan vollendet (Brut-Leiste v (8) |
| corvus_glaive | 0% | 10% | 14 / 16 | Die Gruppe hat 2 K.O.-Marker. (4) |
| doctor_octopus | 60% | 90% | 25 / 25 | Doctor Octopus hat seinen Plan vollendet (Zerstö (1) |
| dormammu | 0% | 40% | 23 / 23 | Dormammu hat seinen Plan vollendet (Ritual-Leist (6) |
| ebony_maw | 20% | 70% | 32 / 28 | Ebony Maw muss eine Masterplan-Karte ziehen, abe (3) |
| electro | 0% | 0% | 21 / 20 | Electro hat an allen Orten Krisen ausgelöst. (10) |
| green_goblin | 0% | 0% | 18 / 17 | Green Goblin bedroht alle Orte. (10) |
| hela | 10% | 10% | 25 / 24 | Alle Helden sind gleichzeitig K.O. (6) |
| kang | 0% | 30% | 29 / 29 | Kang muss eine Masterplan-Karte ziehen, aber das (7) |
| killmonger | 50% | 60% | 35 / 32 | Killmonger muss eine Masterplan-Karte ziehen, ab (2) |
| kingpin | 0% | 10% | 26 / 29 | Kingpin hat alle sechs Pläne abgelegt. (9) |
| kraven | 0% | 0% | 18 / 19 | Kraven hat alle Helden gleichzeitig K.O. geschla (8) |
| loki | 30% | 20% | 31 / 30 | Loki muss eine Masterplan-Karte ziehen, aber das (8) |
| modok | 20% | 20% | 13 / 17 | Alle Heldenkarten in der Storyline sind verdeckt (8) |
| mysterio | 0% | 30% | 29 / 28 | Mysterio muss eine Masterplan-Karte ziehen, aber (6) |
| proxima_midnight | 10% | 20% | 21 / 24 | Proxima Midnight hat seinen Plan vollendet (Slau (8) |
| red_skull | 10% | 50% | 25 / 26 | Red Skull hat seinen Plan vollendet (Furcht-Leis (5) |
| rhino | 0% | 10% | 34 / 33 | Rhino muss eine Masterplan-Karte ziehen, aber da (8) |
| ronan | 20% | 10% | 16 / 19 | Die Gruppe hat 4 K.O.-Marker. (9) |
| sandman | 0% | 0% | 30 / 29 | Sandman muss eine Masterplan-Karte ziehen, aber  (5) |
| scarlet_witch_villain | 0% | 40% | 24 / 24 | Alle Darkhold-Seiten wurden beseitigt. (5) |
| taskmaster | 0% | 30% | 37 / 35 | Taskmaster muss eine Masterplan-Karte ziehen, ab (4) |
| ultron | 10% | 50% | 23 / 22 | Alle Orte sind vollständig belegt. (5) |
| venom | 0% | 80% | 28 / 27 | Venom hat alle Helden ausgeschaltet. (2) |
| vulture | 10% | 10% | 16 / 16 | Vulture hat seinen Plan vollendet (Beute-Leiste  (9) |

Gesamt: einfach 12%, Planer 30% · 280 Partien je Bot · 441 s

## Einordnung (Schätzung, keine Messung)

- Bei 10–20 Partien je Zelle schwankt eine Quote um etwa ±10–20 Prozentpunkte. Nur große
  Abstände sind aussagekräftig.
- Die Bots spielen schwächer als Menschen: Entscheidungen bei Auswahlfragen sind zufällig, und
  der Planer schaut nie in den Schurkenzug. Absolute Siegquoten sind daher Untergrenzen; der
  Vergleich zwischen Schurken ist aussagekräftiger.
- Auffällig leicht (Planer ≥ 70 % im normalen Spiel): Baron Zemo, Doctor Octopus, Killmonger.
- Auffällig schwer (Planer ≤ 5 % im normalen Spiel): Electro, Green Goblin, Hela, Kang, MODOK,
  Rhino, Sandman, Sinister Six, Thanos, Vulture. Bei Electro, Green Goblin und Vulture endet fast
  jede Partie über dieselbe Sonderniederlage; dort lohnt ein Abgleich der Datenwerte mit den
  Originalkarten zuerst.
- Im Solomodus enden die meisten Partien, weil der Held K.O. geht. Das spricht eher dafür, dass
  die Bots ihre gemeinsame Hand nicht schützen, als für einen Regelfehler.
