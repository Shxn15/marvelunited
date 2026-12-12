# Marvel United – Storyline Heroes

Iron Man und Black Widow treten im lokalen Hot-Seat gegen Ultron an. Jede Partie beginnt mit sechs zufällig gezogenen Orten aus acht verschiedenen Karten. Die Figuren, Figurenporträts und Ortsillustrationen sind im Projekt enthalten.

![Spielbrett mit den drei Miniaturen](docs/spielbrett.png)

[Detailansicht von Iron Man und Black Widow](docs/miniaturen.png)

Die beiden Heldendecks mit je zwölf Karten, Ultrons zwölf Masterplan-Karten, die sechs Bedrohungen und der Upload stammen aus der Spielvariante dieses Projekts. Die acht Ortskarten bestimmen die Plätze, die Startbelegung und die optionalen Aktionen am Zugende.

## Starten

1. Godot **4.3** (oder neuer) installieren.
2. In Godot den Ordner als Projekt importieren (`project.godot`) und F5 drücken.

### Steuerung

- **Kartenhand** (unten, als Fächer): Maus über eine Karte hebt sie an, ein Klick spielt sie aus bzw. wirft sie bei Schaden ab.
- **Aktionen** (rechts): Symbole einsetzen. Bewegen geht auch per Klick auf einen hervorgehobenen Ort.
- **Brett drehen:** linke Maustaste gedrückt halten und ziehen (waagerecht drehen, senkrecht neigen).
- **Zoom:** Mausrad. Beim Ranzoomen wandert der Fokus zum Helden, der gerade am Zug ist.
- **Ortsdetails** erscheinen beim Überfahren der Karte mit der Maus.
- **Nahansicht** per Rechtsklick auf einen Ort oder Klick auf das Porträt rechts. Ein weiterer Rechtsklick oder **R** zeigt wieder das ganze Brett.
- **Alt + Ziehen** dreht die Miniaturen um ihre eigene Achse.
- **Protokoll:** kleiner Button oben rechts.
- **Storyline:** oben.

## Ortskarten

Blau steht für Zivilisten, Rot mit Maske für Handlanger. Die Tabelle zeigt den Aufbau **vor** Ultrons erstem Zug. Der Masterplan kann die Belegung schon vor der ersten Heldenkarte verändern.

| Ort | Plätze | Blau | Rot | Optionale Aktion am Zugende |
| --- | ---: | ---: | ---: | --- |
| S.H.I.E.L.D. Headquarters | 4 | 1 | 1 | Eine Handkarte unter das eigene Deck legen und einen Krisenmarker von einem beliebigen Ziel entfernen. |
| Stark Labs | 4 | 1 | 2 | Eine Handkarte gegen eine eigene Karte in der Storyline tauschen. Die Position bleibt erhalten. Der Tausch löst keinen Soforteffekt aus. |
| Central Park | 5 | 2 | 2 | Bis zu zwei beliebig kombinierte Marker von hier an andere Orte mit freien Plätzen verschieben. Die Ziele dürfen unterschiedlich sein. |
| Avengers Mansion | 3 | 1 | 0 | Die Hand auf drei Karten auffüllen. |
| Times Square | 5 | 2 | 1 | Hier einen Zivilisten retten. Er zählt für die Mission. |
| Avengers Tower | 3 | 1 | 0 | Eine Karte aus dem eigenen Deck wählen, den Rest mischen und die gewählte Karte obenauf legen. |
| S.H.I.E.L.D. Helicarrier | 4 | 1 | 2 | Die eigene Figur an einen beliebigen anderen Ort bewegen. |
| New York Police Headquarters | 4 | 2 | 1 | Einen Handlanger an einem beliebigen Ort entfernen. Die Mission bleibt unverändert. |

Eine Bedrohung blockiert die Ortsaktion, bis sie beseitigt ist. Das grüne Häkchen zeigt die Freigabe. Bei einem gültigen Ziel erscheint die Aktion rechts. **Zug beenden** überspringt sie. Im Central Park beendet **Fertig** das Verschieben vorzeitig.

Krisenmarker und Upload sind getrennte Spielwerte. Ultrons aktueller Masterplan erzeugt keine Krisenmarker. Daher erscheint die Aktion des S.H.I.E.L.D.-Hauptquartiers erst in Szenarien, die Krisen erzeugen. Beispielsweise platziert `{"op":"add_crisis","target":"location","where":"here","amount":1}` einen Marker am Ort des Effekts.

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
- Wer die letzte Handkarte abwirft, ist K.O.: Die Figur kippt um, der Held wird von allen Effekten ignoriert, und das BAM! des Tableaus wird ausgelöst.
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
  location_effects.gd    Ortsaktionen und Folgeentscheidungen
  content_db.gd          Lädt die JSON-Daten
  *_state.gd, *_card.gd  Datenmodelle
  deck.gd, sym.gd        Kartenstapel, Symbole/Marker
scripts/view/            <- Darstellung
  board_view.gd          3D-Brett, Kamera, Licht, Miniaturen
  board_mesh.gd          Kartengeometrie, Druckflächen und Schatten
  location_view.gd       ein Ort (Plattform, Markerplätze, Bedrohung)
  puck.gd                Figur, Sockel und Bewegungsanimation
  hud.gd                 2D-Oberfläche (Storyline, Aktionen, Protokoll, Tooltip)
  hand_view.gd           Kartenhand als Fächer
  card_view.gd           Handkarte mit Porträt oder eigenem Bild
scenes/main.tscn, puck.tscn
tests/board_test.gd      Import, Spielfiguren, Kamera und Kartenauswahl
tests/locations_test.gd  Ortsregeln und alle 28 möglichen Kombinationen
tests/sim_test.gd        200 Bot-Partien + Konsistenzprüfungen
tests/screenshot.gd      Startet das Spiel und speichert einen Screenshot
assets/models/           Drei für den Spielbetrieb optimierte GLB-Dateien
assets/textures/         Ortskarten, Marker, Symbole und Figurenporträts
assets/fonts/            Barlow Condensed und Manrope mit OFL-Lizenzen
```

## Erweitern

**Neuer Held:** eine Datei `data/heroes/<id>.json` anlegen (`iron_man.json` als Vorlage) und die ID in `scenario.json` unter `heroes` eintragen. 2–4 Helden funktionieren, die Lebenspunkte des Schurken skalieren über `health`.

**Neuer Schurke:** eine Datei `data/villains/<id>.json` anlegen und in `scenario.json` unter `villain` eintragen. Die Upload-Leiste ist optional (`plot.max` weglassen = keine Leiste).

**Neuer Ort:** in `data/locations/` ergänzen.

**Effekte** werden in den Daten als `{"op": "...", ...}` beschrieben. Vorhandene Operationen:
- `damage_heroes`, `advance_plot`, `spawn`
- `defeat_thugs`, `rescue_civilians`, `gain_tokens`
- `draw`, `move_hero`, `invulnerable`
- `discard_for_crisis`, `add_crisis`, `swap_storyline`, `relocate_tokens`, `draw_to`, `search_deck`, `discard_thug`
- `set_villain_interval`, `set_villain_damageable`, `log`

Ortsangaben (`where`):
- feste Orte: `here`, `villain`, `adjacent`, `here_and_adjacent`, `villain_and_adjacent`, `all`
- Spieler wählt: `choose_adjacent`, `choose_any`

Eine neue Operation ist eine Funktion `func(game, params, ctx)` in `effect_library.gd`, eingetragen mit `register("name", funktion)`.

Bedrohungen haben drei Auslöser (`trigger`): `bam`, `villain_arrives` oder `constant`. Dazu kommen Dauereffekte über `passives`, aktuell `villain_invulnerable` und `no_draw_here`. Neue Passives prüft man im Controller mit `loc.has_passive("...")`.

**Modelle und Texturen:**
- Bei Held, Schurke und Ort gibt es die Felder `model` (z. B. `res://assets/models/iron_man.glb`) und `texture`.
- Ein gesetztes `model` ersetzt den Puck bzw. wird auf den Ort gesetzt, `texture` landet auf Puck bzw. Plattform.
- Die Ortskarten verwenden den mittleren Bildausschnitt der WebP-Dateien. Die tatsächliche Belegung und die aktuellen Bedrohungen werden in 3D darübergelegt.
- Heldenkarten übernehmen das Porträt aus `TableStyle.PORTRAITS`. Das optionale Feld `art` übersteuert es.

**Eigene Figurenmodelle (.glb):**
- Datei nach `assets/models/` legen und beim Helden bzw. Schurken eintragen: `"model": "res://assets/models/<datei>.glb"`.
- Das Modell wird automatisch auf Spielfigurengröße skaliert (`Puck.MODEL_HEIGHT`) und mittig auf einen flachen Sockel in der Figurenfarbe gestellt (Gold für den aktiven Helden).
- Es schaut anfangs zur Kamera und wird bei K.O. hingelegt und abgedunkelt.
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
godot --headless --script res://tests/locations_test.gd
godot --headless --script res://tests/board_test.gd
godot --headless --script res://tests/sim_test.gd
```

Für einen reproduzierbaren Screenshot in einem grafischen Godot-Fenster kann ein Seed als letztes Argument übergeben werden. Für die Nahansichten ersetze `board` durch `heroes` oder `villain`.

```bash
godot --script res://tests/screenshot.gd -- spielbrett.png 0 board 26
```
