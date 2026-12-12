# Storyline Heroes – Prototyp (Godot 4)

Kooperatives Helden-gegen-Schurken-Kartenspiel als digitaler Prototyp.
Die Helden spielen abwechselnd (Hot-Seat) gegen einen Schurken, der von seinem
gemischten Masterplan-Deck gesteuert wird.

Aktuell enthalten (alles Platzhalter, eigene Inhalte):

| Typ | Inhalt |
| --- | --- |
| Helden | **Volt** und **Shade**, je 12 Karten (blaue Pucks) |
| Schurke | **Nullcore** mit Tableau (BAM!, Überlauf, Upload-Leiste), 12 Masterplan-Karten, 6 Bedrohungen (roter Puck) |
| Orte | 8 Orte mit Zugende-Effekten, davon werden 6 zufällig ausgelegt |

Keine Gadgets, keine Herausforderungen, kein Solo-Modus.

## Starten

1. Godot **4.3** (oder neuer) installieren.
2. In Godot den Ordner als Projekt importieren (`project.godot`) und F5 drücken.

Steuerung:
- **Kartenhand** (unten, als Fächer): Maus über eine Karte hebt sie an, ein Klick spielt sie aus bzw. wirft sie bei Schaden ab.
- **Aktionen** (rechts): Symbole einsetzen. Bewegen geht auch per Klick auf einen hervorgehobenen Ort.
- **Brett drehen:** linke Maustaste gedrückt halten und ziehen (waagerecht drehen, senkrecht neigen).
- **Zoom:** Mausrad. Beim Ranzoomen wandert der Fokus zum Helden, der gerade am Zug ist.
- **Ortsdetails:** Tooltip, wenn die Maus über einem Ort steht.
- **Protokoll:** kleiner Button oben rechts.
- **Storyline:** oben.

## Umgesetzte Regeln

**Aufbau**
- 6 zufällige Orte mit ihren Startmarkern.
- Bedrohungen mischen, je eine pro Ort. Sie verdecken den Zugende-Effekt des Ortes.
- Masterplan mischen, der Schurke startet an einem zufälligen Ort.
- Die Helden starten am gegenüberliegenden Ort.
- Die Heldendecks werden gemischt, jeder Held zieht 3 Karten.
- Die Lebenspunkte des Schurken richten sich nach der Heldenanzahl.

**Schurkenzug** (das Spiel beginnt damit). Der Schurke zieht eine Masterplan-Karte und arbeitet sie von oben nach unten ab:
1. Im Uhrzeigersinn bewegen. Danach lösen „Schurke kommt an“-Bedrohungen am Zielort aus, auch bei Bewegung 0.
2. BAM!: der Effekt des Schurken-Tableaus plus alle BAM!-Bedrohungen.
3. Handlanger und Zivilisten platzieren (links / Schurkenort / rechts, im Uhrzeigersinn, jeweils erst Handlanger). Ist kein Platz frei, greift der Überlauf-Effekt.
4. Spezialeffekt.

**Heldenzug**
1. Eine Karte ziehen. Wer K.O. war, steht wieder auf und zieht bis zu 4 Karten. Bei leerem Deck wird keine Karte gezogen.
2. Eine Karte in die Storyline spielen.
3. Die Symbole der eigenen Karte plus die Symbole der vorherigen Heldenkarte in der Storyline nutzen (auch über eine Schurkenkarte hinweg). Den Spezialeffekt darf nur der Besitzer nutzen.
   - Bewegung: zu einem angrenzenden Ort.
   - Angriff: einen Handlanger besiegen, einem Schergen 1 Schaden zufügen oder (nach 2 Missionen) dem Schurken 1 Schaden zufügen.
   - Heldentat: einen Zivilisten retten oder einen Marker auf eine Bedrohung legen.
   - Joker: eine beliebige dieser Aktionen.
   - Aktionsmarker kann man aufbewahren und in späteren Zügen einsetzen.
4. Ortseffekt: optional, aber nur, wenn keine Bedrohung den Ort verdeckt.

**Zugfolge**
- Nach je 3 Heldenkarten folgt ein Schurkenzug.
- Nach der 1. Mission steht der Schurke unter Druck und zieht schon nach je 2 Heldenkarten.

**Missionen** (9 Zivilisten, 9 Handlanger, 4 Bedrohungen)
- 1. erfüllte Mission: Der Schurke steht unter Druck.
- 2. erfüllte Mission: Der Schurke kann Schaden erleiden.
- 3. erfüllte Mission: Jeder Held zieht sofort 1 Karte.

**Schaden und K.O.**
- Pro Schaden legt der Held 1 Handkarte (eigene Wahl) unter sein Deck.
- Wer die letzte Handkarte abwirft, ist K.O.: Der Puck kippt um, der Held wird von allen Effekten ignoriert, und das BAM! des Tableaus wird ausgelöst.
- Wer seine letzte Karte selbst spielt, führt den Zug noch zu Ende und ist danach K.O.

**Sieg / Niederlage**
- Sieg: Die Lebenspunkte des Schurken fallen auf 0.
- Niederlage, wenn eines davon eintritt:
  - Der Schurke soll eine Karte ziehen, aber sein Deck ist leer.
  - Ein Held beginnt seinen Zug ohne Karten in Hand und Deck.
  - Die Schurkenplan-Leiste ist voll.

## Projektstruktur

```
data/                    <- ALLE Spielinhalte als JSON (ohne Code erweiterbar)
  heroes/*.json          Helden + 12-Karten-Decks
  villains/*.json        Schurke: Tableau, Masterplan, Bedrohungen
  locations/*.json       Orte (eine Datei kann ein Array enthalten)
  scenario.json          Welche Helden/Schurke, Missionen, Belohnungen, Startwerte
scripts/core/            <- Regel-Engine, komplett ohne Grafik
  game_controller.gd     Spielablauf, Aktionen, Schritt-Warteschlange
  effect_library.gd      Registry aller Effekt-Operationen ("op")
  content_db.gd          Lädt die JSON-Daten
  *_state.gd, *_card.gd  Datenmodelle
  deck.gd, sym.gd        Kartenstapel, Symbole/Marker
scripts/view/            <- Darstellung
  board_view.gd          3D-Brett, Kamera, Licht, Pucks
  location_view.gd       ein Ort (Plattform, Markerplätze, Bedrohung)
  puck.gd                Figur (Puck oder später 3D-Modell)
  hud.gd                 2D-Oberfläche (Storyline, Aktionen, Protokoll, Tooltip)
  hand_view.gd           Kartenhand als Fächer
  card_view.gd           einzelne Karte (später mit Kartenbild über HeroCard.art)
scenes/main.tscn, puck.tscn
tests/sim_test.gd        Headless: 200 Bot-Partien + Konsistenzprüfungen
tests/screenshot.gd      Startet das Spiel und speichert einen Screenshot
assets/models, assets/textures   <- hier eure Modelle/Texturen ablegen
```

## Erweitern

**Neuer Held:** eine Datei `data/heroes/<id>.json` anlegen (Volt als Vorlage) und die ID in `scenario.json` unter `heroes` eintragen. 2–4 Helden funktionieren, die Lebenspunkte des Schurken skalieren über `health`.

**Neuer Schurke:** eine Datei `data/villains/<id>.json` anlegen und in `scenario.json` unter `villain` eintragen. Die Upload-Leiste ist optional (`plot.max` weglassen = keine Leiste).

**Neuer Ort:** in `data/locations/` ergänzen.

**Effekte** werden in den Daten als `{"op": "...", ...}` beschrieben. Vorhandene Operationen:
- `damage_heroes`, `advance_plot`, `spawn`
- `defeat_thugs`, `rescue_civilians`, `gain_tokens`
- `draw`, `move_hero`, `invulnerable`
- `set_villain_interval`, `set_villain_damageable`, `log`

Ortsangaben (`where`):
- feste Orte: `here`, `villain`, `adjacent`, `here_and_adjacent`, `villain_and_adjacent`, `all`
- Spieler wählt: `choose_adjacent`, `choose_any`

Eine neue Operation ist eine Funktion `func(game, params, ctx)` in `effect_library.gd`, eingetragen mit `register("name", funktion)`.

Bedrohungen haben drei Auslöser (`trigger`): `bam`, `villain_arrives` oder `constant`. Dazu kommen Dauereffekte über `passives`, aktuell `villain_invulnerable` und `no_draw_here`. Neue Passives prüft man im Controller mit `loc.has_passive("...")`.

**Modelle und Texturen:**
- Bei Held, Schurke und Ort gibt es die Felder `model` (z. B. `res://assets/models/volt.glb`) und `texture`.
- Ein gesetztes `model` ersetzt den Puck bzw. wird auf den Ort gesetzt, `texture` landet auf Puck bzw. Plattform.
- Karten haben ein Feld `art` für spätere Kartenbilder.

**Eigene Figurenmodelle (.glb):**
- Datei nach `assets/models/` legen und beim Helden bzw. Schurken eintragen: `"model": "res://assets/models/<datei>.glb"`.
- Das Modell wird automatisch auf Spielfigurengröße skaliert (`Puck.MODEL_HEIGHT`) und mittig auf einen flachen Sockel in der Figurenfarbe gestellt (blau Held, rot Schurke).
- Es schaut immer zur Kamera und wird bei K.O. hingelegt und abgedunkelt.
- Ohne Modell erscheint der runde Puck.

**Online-Modus (später):**
- Alle Spielerentscheidungen laufen über `GameController.perform(action)` und `resolve_choice(index)`. `action` ist ein einfaches Dictionary.
- Der Zufall läuft über ein seed-bares RNG (`setup(db, seed)`).
- Ein Server kann also Aktionen und Seed verteilen, und alle Clients rechnen deterministisch dasselbe Spiel.

## Windows-EXE bauen

`export_presets.cfg` enthält bereits ein fertiges Preset „Windows Desktop“: Die Spieldaten (`data/*.json`) werden mitexportiert, und das Spiel steckt komplett in einer einzigen EXE.

- **Im Editor:** Projekt → Exportieren → „Windows Desktop“ → Projekt exportieren. Beim ersten Mal fragt Godot nach den Export-Templates, diese über „Manage Export Templates“ herunterladen.
- **Per Kommandozeile:**

```bash
godot --headless --export-release "Windows Desktop" build/windows/StorylineHeroes.exe
```

## Tests

```bash
godot --headless --import
godot --headless --script res://tests/sim_test.gd
```
