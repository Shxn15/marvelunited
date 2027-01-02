# Neue Inhalte einbauen (Helden, Schurken, Orte, Karten, Seasons)

Checkliste für neue Figuren und Spielbretter, z. B. für Season 2. Jede Figur ist
zuerst **Daten** (`data/`), Code nur für Regeln, die die Daten nicht ausdrücken.
Die Engine und die Ansicht fragen nie nach einer Figuren-ID (`tools/check_code.py`).

Nach jedem Schritt:

```bash
godot --headless --editor --import            # neue Bilder und neue class_name-Skripte
tools/run_tests.sh content_check_test effect_coverage_test hero_specials_test
python3 tools/check_card_symbols.py           # Symbole auf den Karten-Scans (Pillow)
```

## Held

1. **Bilder** nach `assets/heroes/<id>/`: `cards/01.webp` … `12.webp`, `portrait.webp`,
   optional `turn.webp` (Zugbanner) und `model.glb`. Rohdateien liegen vorher in `uploads/`.
   Der Umriss für das Holo-Podest (auch bei Schurken) entsteht mit `tools/make_figure_masks.py` in
   `assets/figures/masks/`, `data/figure_edges.json` und `data/figure_heads.json` (Lage des Kopfes für den Endbildschirm); ohne ihn bleibt das Bild ganz und `tests/holo_stand_test.gd` meldet ihn.
   Bei Schurken danach `tools/make_villain_ink.py` mit demselben Bilderordner starten: Es tuscht das Porträt
   für die Impact-Bilder am Spielende (`assets/figures/ink/`, `data/villain_ink.json`). Ohne Tusche-Bild
   entfällt der Impact, `tests/end_screen_test.gd` meldet es.
   Trage für neue Schurken die Lage des Gesichts in `data/villain_faces.json` ein (links, rechts, Scheitel, Kinn
   als Anteil des Porträts), damit die obere Leiste, ihr Fenster und der Riese am Himmel der Menüs den Kopf ganz
   zeigen; ohne Eintrag gilt ein üblicher Ausschnitt. Der fünfte Wert (0 bis 1) sagt, wie stark Rot und Gelb des
   Bildes dabei glühen: 1, wenn nur Augen oder Waffen so gefärbt sind, um 0.2 bei einem ganz roten oder gelben Kostüm.
2. **Daten** `data/heroes/<id>.json` (Vorlage: `data/heroes/okoye.json`):
   - `id`, `name`, `color`, `teams` (Filter in der Auswahl), `expansion` (Set),
     `mutant` (`true`, wenn Schurkenregeln den Helden als Mutanten zählen),
     `aliases` (weitere Suchnamen, z. B. `["Logan"]`),
     `season` (`"Season 2"`; ohne Angabe gilt Season 1), optional `portrait_frame: "warm"`.
   - `deck`: zwölf Karten (`count` für Kopien), je `id`, `name`, `symbols`
     (`move`, `attack`, `heroic`, `wild`), `art`, optional `special` mit deutschem `text`
     und `effects` (Effekt-Operationen) und `starting_hand: true` für Karten mit
     „Starting Hand“ auf der Rückseite (liegen nach dem Mischen oben). `bottom_of_deck: true` legt die
     Karte nach unten, `must_play: true` heißt: Sie muss als Nächstes gespielt werden.
   - `equipment` (Zusatzregel „Ausrüstung“, `scripts/core/equipment.gd`): je Karte `id`, `name`, `use`, `text`,
     `back_text`, `recharge`, `art` und `back`. `recharge` ist leer oder eine Art aus
     `scripts/core/equipment_charge.gd`: `"token"` (mit `pay`: `tokens`, `kinds`, `cards`), `"ko"`, `"two_thugs"`,
     `"plain_card"`. `spider_man: true` zählt für Karten, die
     einen anderen Spider-Man suchen (`hero_replacement.gd`).
3. **Fähigkeiten:** Erst vorhandene Operationen nutzen (siehe README, „Effekte“, und
   `hero_effects.gd`). Eine Operation, die nur dieser Held hat, kommt in
   `scripts/core/heroes/<id>.gd` mit `static func register_into(library)` und wird in
   `HeroEffects.HERO_RULES` eingetragen (`content_check_test` prüft beides).
   - Wirkt die Fähigkeit **schon beim Ausspielen** (für den ganzen Zug, oder bis zum
     nächsten Zug), registriere sie mit `library.register("op", fn, true)`.
   - **Dauerhafter Schutz** bis zum nächsten eigenen Zug: `hero.guards["id"] = true`
     setzen und mit `library.register_guard(id, stage, priority, handler, step)`
     anmelden. Stufen: `cover` (ein anderer Held übernimmt), `dodge` (der Held weicht aus
     oder lenkt um), `last_card` (letzte Handkarte bleibt). Beispiele: `okoye.gd`,
     `hawkeye.gd`, `moon_knight.gd`, `spider_ham.gd`, `adam_warlock.gd`.
   - **Zeitpunkte im Zug:** `library.register_hook("turn_start" | "card_played" | "turn_end", fn)`
     (Beispiel: Toony Web in `spider_ham.gd`). `"before_draw"` und `"villain_turn_start"` geben Schritte
     zurück, die vor dem Ziehen oder vor dem Masterplan ablaufen (`dagger.gd`, `boom_boom.gd`).
     `"villain_ends_move"` läuft, wenn der Schurke seine Bewegung beendet, bevor die Bedrohung dort reagiert.
   - **Nicht einsetzbar?** Den Grund nennt `library.register_blocker("op", fn)` (`cloak.gd`).
   - **Vorübergehend nicht im Spiel:** `hero.away` zusammen mit `hero.ko` setzen (`cloak.gd`); damit
     übergehen ihn alle Regeln. `hero.knocked_out()` sagt, ob er wirklich K.O. ist.
   - **Eigene Zugaktion** (ein Knopf neben Bewegung, Angriff …):
     `library.register_action(kind, offer, run, button_text)` (Beispiel: Master Marksman
     in `hawkeye.gd`).
   - Setzt eine Fähigkeit einen gemeinsamen Merker für den nächsten Masterplan (z. B.
     `skip_next_plan`), trägt sie ihren Kartennamen in `game.effect_titles` ein; die
     allgemeinen Regeln nennen keine Figur.
4. **Test:** `tests/hero_specials_test.gd` meldet „keine Prüfung für <op>“, bis dort eine
   Prüfung gegen den gedruckten Kartentext ergänzt ist (ein `match`-Zweig in `_check_card`).

## Schurke

1. Bilder nach `assets/textures/<id>/`: `1.webp` … `12.webp` (Masterpläne),
   `threat1.webp` … `threat6.webp`, `dashboard.webp`, `back.webp`.
   In `data/threat_fields.json` steht für jede Bedrohungskarte die Mitte ihrer
   aufgedruckten Symbolfelder von links nach rechts, in Tausendsteln der Kartenbreite und
   -höhe: Dort landen die Spielsteine. `threat_pieces_test` nennt Karten ohne Eintrag.
2. `data/villains/<id>.json`: `health` für 2/3/4 Helden (Solo nutzt 3), `bam`, `overflow`,
   zwölf `master_plan`-Karten, sechs `threats`, Regelwerte wie im README unter
   „Neuer Schurke“ beschrieben. Schergen mit „#Helden + X“ Leben:
   `"health": {"base": X, "per_hero": 1}`. Bewegung `"movement": "marked"` zieht zu dem
   Ort, den `movement_target()` der Regeldatei nennt (Hunted-Held, Senator Kelly);
   `most_heroes` und `charge` beachten `direction`.
3. Sonderregeln nur in `scripts/core/villains/<id>.gd` (erweitert `VillainBehaviour`,
   wird über die ID automatisch geladen). Ein fehlender Einstiegspunkt kommt mit
   neutralem Standard nach `villain_behaviour.gd`. Effekt-Operationen, die nur dieser
   Schurke hat, registriert dieselbe Datei mit `static func register_into(library)`;
   sie wird in `VillainEffects.VILLAIN_RULES` eingetragen. Hilfen für Ziele, Schaden und
   Ablegen liegen in `expansion_villain_effects.gd` (`Kit.choose`, `Kit.damage`,
   `Kit.discard` …). `tools/check_code.py` meldet eine Operation mit nur einem Nutzer in
   einer gemeinsamen Datei.
   - **Passive** einer Bedrohung (`"passives": [...]`) stehen mit ihrer Regel in
     `scripts/core/passives.gd`; ein neues Passiv kommt dort zuerst hinein
     (`content_check_test` prüft Daten und Code dagegen). Texte nennen die Karte über
     `Passives.card_name(game, id)`.
   - **Zweite Figur** (Geschwisterpaar wie Scarlet Witch & Quicksilver): `pawn` (`name`, `art`)
     benennt die eigene Figur des Schurken, die Regeldatei liefert weitere Figuren über
     `companions()` (`VillainCompanion`: Ort, Leben, Porträt). Brett, Angriffsaktion und
     Effekt-Angriffe kennen sie dann; Schaden regelt `damage_companion()`, den Sieg
     `defeat_wins()`.
   - **BAM! mit eigenem Schaden** (im Code statt als `damage_heroes`): `bam_targets()` nennt
     die Helden, die er sicher trifft. Sie rutschen beim Schlag des Schurken zurück;
     `bam_hits_test` vergleicht die Angabe mit dem Schaden.
   - **Marker auf dem Brett:** `board_markers()` nennt sie; mit `name` und `text` erklären sie auch die
     Ortsfenster und die Handys (`scripts/view/place_tokens.gd` sammelt alles, was an einem Ort liegt).
     `own_missions()` zeigt eigene Missionen des Schurken über dem Dashboard. `super_villain_tokens` (Liste der
     Aktionsmarker für die Helden) gibt den Schurken für den Modus Super Villain frei. `first_card` legt einen
     Masterplan nach dem Mischen nach oben, `opposite_locations` legt zwei Orte gegenüber.
   - **Sieg nur durch Missionen:** `invulnerable` zusammen mit `missions_win` (`immortus.json`). `turn_direction`
     in `GameState` dreht die Zugfolge um.
4. `effect_coverage_test` spielt jeden Masterplan und jede Bedrohung einmal; eine eigene
   Regel bekommt einen gezielten Test (Vorbild: `tests/villains_test.gd`).

## Ort

`data/locations/<datei>.json` (eine Datei darf viele Orte enthalten): `id`, `name`,
`expansion`, `slots` (1–6), `start` (Marker), `texture`, `end_of_turn` mit `text` und
`effects`, optional `permanent_text` für eine Regel, die dort immer gilt, und `hero_starts` (`rule` und ihre Werte, siehe
`multiverse_locations.gd`) für eine Regel am Zugbeginn. Neue Orte sind sofort im Ortspool der Auswahl.

## Karte (3D-Spielbrett)

`data/maps/<id>.json`: `name`, `scene` (Szene unter dem Brett), `sky_shader`,
`panorama`, `traffic` (Szene hat einen Knoten `Traffic`), `camera_distance`,
`music` (Ordnername der eigenen Musik). Die Szene liegt unter `maps/<id>/`
(Vorbild: `maps/manhattan/`). Gibt es mehrere Karten, erscheint in den Einstellungen
unter **Spieltisch** eine Auswahl.

## Season

Eine Season ist nur das Feld `season` an Held, Schurke oder Ort. In der Auswahl und in der Galerie steht
sie im Filter, sobald es mehr als eine gibt.

## Galerie

Die Galerie zeigt neue Helden und Schurken von selbst: Porträt, Karten, Gefahren, Tafel und Aufbau kommen aus
denselben Daten wie im Spiel, und die Wand rückt zusammen (`scripts/view/gallery/wall_layout.gd`). Biografie und
Strategie sind Texte in `data/hero_profiles.json` unter der ID des Helden oder Schurken:
`{"biography": "…", "strategy": "…", "source": "https://…"}`. Fehlt ein Text, fehlt die Seite. Etwa 480 Zeichen
passen auf die Tafel, mehr wird gescrollt. Die Comic-Seite neben der Biografie entsteht aus den Zeichnungen auf den
Karten ohne Spezialtext. `tests/gallery_test.gd` prüft, dass jede Seite etwas zeigt und jedes Bild da ist.
