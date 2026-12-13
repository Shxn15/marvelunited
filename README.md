# Marvel United – Storyline Heroes

Iron Man und Black Widow treten im lokalen Hot-Seat gegen Ultron an. Jede Partie beginnt mit sechs zufällig gezogenen Orten aus acht verschiedenen Karten. Die Figuren, Figurenporträts und Ortsillustrationen sind im Projekt enthalten.

[Detailansicht von Iron Man und Black Widow](docs/miniaturen.png)

Die beiden Heldendecks enthalten jeweils zwölf Karten. Kartenvorderseiten und Aktionsstreifen nutzen dieselben Bilder. Iron Man verteilt mit **Kampfanalyse** oder **Starks Ressourcen** zwei Angriffs- bzw. Bewegungsmarker. Beide dürfen an denselben Helden gehen. **Aufladen** füllt die Hand auf drei Karten auf. Black Widow kann mit **Verhör** die oberste Masterplan-Karte ansehen und sie oben lassen oder unter das Deck legen.

In der Tischmitte liegen Ultrons Dashboard und drei Missionskarten. Die zwölf Masterplan-Karten und sechs Bedrohungen verwenden die hochgeladenen Motive. Identische Kartenvorderseiten teilen sich eine Textur, jede Karte ist einzeln im Stapel enthalten.

## Ultron

Ultron startet bei zwei, drei oder vier Helden mit **4, 8 oder 11 Lebenspunkten**. Der Schurkenzug zeigt die gezogene Karte, die Bewegung und die einzelnen Effekte. Bei einer Entscheidung pausiert der Ablauf.

- **BAM!** legt drei Handlanger an Ultrons Ort. Jeder Held dort erleidet einen Schaden. Die Klone lösen ihren Effekt bei einem BAM! des Masterplans zusätzlich aus.
- **Überlauf** verschiebt einen Marker im Uhrzeigersinn bis zum nächsten freien Platz. Sobald alle Orte vollständig belegt sind, gewinnt Ultron.
- **Encephalo-Ray** verursacht pro Held einen Schaden je eigenem Krisenmarker. Anschließend wählt ihr einen Helden für einen weiteren Krisenmarker.
- **Mesmerize** gibt jedem Helden bei Ultron oder an einem Nachbarort einen Krisenmarker. Jeder Ort ohne Helden erhält einen Handlanger.
- **Duplication** legt bei Ultrons Ankunft einen Handlanger an diesen Ort. **Ultron Virus** lässt die Helden, die dort starten, nach dem Ausspielen der Karte ein Symbol ihrer Wahl ignorieren. Drei Heldentaten beseitigen die jeweilige Bedrohung.
- **Ultron Clone** hat vier Lebenspunkte. Bei einem BAM! legt er einen Handlanger an seinen Ort. Die Helden dort können das verhindern, indem jeder von ihnen einen Schaden nimmt.

## Neue Helden und Auswahl

Beim normalen Spielstart 2–4 Helden aus dem Raster wählen. Die Auswahlreihenfolge ist die Zugfolge. Captain America, Captain Marvel, Hulk, Ant-Man und Wasp ergänzen die bestehenden Helden. Optionale Kartenbilder und Portraits befinden sich in `%AppData%/Marvel United/Hero Art/cards` bzw. `portraits`; alternativ können PNG-, WebP- und JPEG-Dateien pro Held in `assets/heroes/<id>/cards/01.png` bis `12.png` (oder z. B. `Captain_America_1.png`) und `assets/heroes/<id>/portrait.png` eingebaut werden. Vorhandene lokale Grafikpakete bleiben kompatibel. Ohne Grafikpaket bleiben die Helden mit Symbolkarten und Pucks spielbar. Die ruhige Kamera bewegt sich mit WASD nun 75 % schneller als in der vorherigen Version.

## Starten

1. Godot **4.3** (oder neuer) installieren.
2. In Godot den Ordner als Projekt importieren (`project.godot`) und F5 drücken.

### Steuerung

1. **Karte spielen.** Bewege die Maus über eine Karte, um die ganze Vorderseite zu sehen. Klicke zum Ausspielen. Die Leiste oben zeigt den unteren Teil der gespielten Karten. Die letzte Karte hat einen goldenen Rahmen.
2. **Aktionen einsetzen.** Links stehen die verwendeten Symbole im Verhältnis zur Gesamtzahl. Verbleibende Symbole sind farbig markiert. Der Blitz aktiviert die Sonderfähigkeit. Der Joker öffnet eine Auswahl.
3. **Figur bewegen.** Ziehe die aktive Miniatur mit der linken Maustaste auf ein leuchtendes Plättchen. Alternativ klickst du erst auf den grünen Pfeil und dann auf das Ziel. Die Zahl am Ort zeigt, wie viele Schritte die kürzeste Strecke kostet. Rechtsklick, Esc oder ein ungültiges Ziel brechen die Bewegung kostenlos ab.
4. **Retten und kämpfen.** Klicke direkt auf einen leuchtenden blauen oder roten Marker. Über Stern und Faust kannst du die Aktion auch links wählen. Bei mehreren Zielen öffnet sich eine Auswahl. Die Bedrohungsleiste am Ort und ein angreifbarer Ultron sind ebenfalls anklickbar.
5. **Zug abschließen.** Unten rechts kannst du den Zug beenden oder dabei den freigespielten Ortseffekt nutzen. Die Einblendung beim Zugwechsel lässt sich per Klick, Leertaste oder Esc überspringen.

**Kamera und Übersicht**

- Unter **Einstellungen** oben rechts lässt sich zwischen **Klassisch (orthografisch)** und **Ruhig (25 Grad Perspektive)** wechseln. Die zweite Kamera nutzt ein enges Sichtfeld mit größerem Abstand und einen festen Bildmaßstab beim Neigen. Die Perspektive und die Verkürzung flacher Karten bleiben sichtbar. Beide Modi behalten Drehung, Zoom und Nahansicht. Die Auswahl wird lokal gespeichert; standardmäßig bleibt die klassische Ansicht aktiv.
- Im ruhigen Kameramodus verschieben **WASD** den Kamerafokus relativ zur Blickrichtung. Ein normaler Linksklick auf einen Ort oder das Dashboard fixiert den Zoom-Fokus, ohne andere Orte auszublenden; Spielaktionen behalten Vorrang. R setzt die Kamera zurück. Der Fokus bleibt beim Zugwechsel erhalten.
- Unter **Einstellungen** lassen sich außerdem die Musiklautstärke (0–100 %, lokal gespeichert) einstellen und der Musikordner der aktuellen Map öffnen. **Nächster Song** überspringt den laufenden Titel; im Musikdialog wird auch der aktuelle Dateiname angezeigt. Eigene MP3-, OGG- und WAV-Dateien in `%AppData%/Marvel United/Custom Music/Maps/Standard` werden beim Start der Map zufällig gemischt. Jeder Titel wird pro Runde einmal abgespielt, anschließend wird neu gemischt; bei mehreren gültigen Titeln werden direkte Wiederholungen nach Möglichkeit vermieden.
- Ziehe auf der Spielfläche, um die Kamera zu drehen und zu neigen. Das Mausrad zoomt. Plättchen und Figuren bleiben auf dem Tisch stehen.
- Halte die Maus kurz über einen Ort, um seine Regeln einzublenden. Ein Rechtsklick auf ein Ortsplättchen oder seine Bedrohung öffnet die Nahansicht. Ein Rechtsklick auf die Brettmitte vergrößert das Dashboard. Ein weiterer Rechtsklick oder **R** stellt die Gesamtansicht wieder her. Mit **Alt + Ziehen** drehst du die Figuren.
- **Übersicht** oben rechts öffnet die Missionsdetails, Helden und das Protokoll. Ein Klick auf ein Porträt in der Übersicht zeigt den Standort.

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

Eine Bedrohung blockiert die Ortsaktion, bis sie beseitigt ist. Das grüne Häkchen zeigt die Freigabe. Bei einem gültigen Ziel erscheint die Aktion über dem gelben Abschlussknopf. **Zug beenden** überspringt sie. Im Central Park beendet **Fertig** das Verschieben vorzeitig.

Die lila Totenköpfe liegen unten links auf den Ortsplättchen. Beim Beseitigen einer Bedrohung fliegt ihr Marker zur lila Mission. Gerettete Zivilisten und besiegte Handlanger fliegen auf die blaue bzw. rote Karte. Eine volle Karte verlässt den Tisch. Die Pfeile über den Karten zeigen die Belohnungen in der Reihenfolge der Abschlüsse. Die Reihenfolge der Missionsarten ist frei.

Das orange Ausrufezeichen kennzeichnet Krisen an den Figuren und offene Entscheidungen im Aktionsbereich. Das S.H.I.E.L.D.-Hauptquartier kann einen Krisenmarker entfernen.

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
  - Bei Ultron sind alle Personenplätze belegt. Andere Schurken können eine eigene Schurkenplan-Leiste verwenden.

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
  mission_dashboard.gd   Schurkenkarte, Missionsfortschritt und Belohnungen
  board_playback.gd      Schurkenzug und Markerflüge in der Reihenfolge der Regelschritte
  board_mesh.gd          Kartengeometrie, Druckflächen und Schatten
  location_view.gd       ein Ort (Plattform, Markerplätze, Bedrohung)
  puck.gd                Figur, Sockel und Bewegungsanimation
  hud.gd                 2D-Oberfläche (Storyline, Aktionen, Protokoll, Tooltip)
  hand_view.gd           Kartenhand als Fächer
  card_view.gd           Handkarte mit verkleinerter und voller Ansicht
  action_art.gd          Symbole und Texturausschnitte
  story_strip.gd         Heldenstreifen und Masterplan
  action_dock.gd         Aktionszähler und Zielwahl
  turn_banner.gd         Zugwechsel mit Warteschlange
scenes/main.tscn, puck.tscn
tests/cards_test.gd      Deckzusammenstellung, Bildausschnitte und Sondereffekte
tests/interaction_test.gd   Eingaben über den Viewport, Reichweite, Kosten und Marker
tests/board_test.gd      Import, Spielfiguren, Kamera und Kartenauswahl
tests/locations_test.gd  Ortsregeln und alle 28 möglichen Kombinationen
tests/ultron_test.gd     12 Karten, 6 Bedrohungen, Schaden und Überlauf
tests/playback_test.gd   Animationsfolge und Missionsabschlüsse in der Hauptszene
tests/sim_test.gd        200 Bot-Partien + Konsistenzprüfungen
tests/screenshot.gd      Startet das Spiel und speichert einen Screenshot
assets/heroes/<id>/      Karten, Porträt, Zugbild und optionales Modell je Held
assets/models/           Weitere Modelle (z. B. Ultron)
assets/textures/         Ortskarten, Marker, Symbole und Figurenporträts
assets/fonts/            Barlow Condensed und Manrope mit OFL-Lizenzen
```

## Erweitern

**Neuer Held:** eine Datei `data/heroes/<id>.json` anlegen (`iron_man.json` als Vorlage) und die ID in `scenario.json` unter `heroes` eintragen. 2–4 Helden funktionieren, die Lebenspunkte des Schurken skalieren über `health`.

**Neuer Schurke:** eine Datei `data/villains/<id>.json` anlegen und in `scenario.json` unter `villain` eintragen. Der Pfad in `dashboard` bestimmt die Karte in der Mitte. Das Feld `art` jeder Bedrohung bzw. Masterplan-Karte benennt die Vorderseite. Mit `overflow.clockwise` wird auf den nächsten freien Platz weitergeleitet. `full_board_loss` löst die Niederlage bei vollem Brett aus. Beide Optionen sind standardmäßig aus. Für eine separate Fortschrittsleiste kann `plot.max` gesetzt werden. Neue Sonderregeln brauchen eine passende Operation oder ein Passiv im Regelcode.

**Neuer Ort:** in `data/locations/` ergänzen.

**Effekte** werden in den Daten als `{"op": "...", ...}` beschrieben. Vorhandene Operationen:
- `damage_heroes`, `advance_plot`, `spawn`
- `encephalo_ray`, `mesmerize`, `clone_spawn`
- `defeat_thugs`, `rescue_civilians`, `gain_tokens`
- `draw`, `move_hero`, `invulnerable`, `interrogate`
- `discard_for_crisis`, `add_crisis`, `swap_storyline`, `relocate_tokens`, `draw_to`, `search_deck`, `discard_thug`
- `set_villain_interval`, `set_villain_damageable`, `log`

Ortsangaben (`where`):
- feste Orte: `here`, `villain`, `adjacent`, `here_and_adjacent`, `villain_and_adjacent`, `all`
- Spieler wählt: `choose_adjacent`, `choose_any`

Eine neue Operation ist eine Funktion `func(game, params, ctx)` in `effect_library.gd`, eingetragen mit `register("name", funktion)`.

Bedrohungen haben drei Auslöser (`trigger`): `bam`, `villain_arrives` oder `constant`. Dazu kommen Dauereffekte über `passives`, aktuell `villain_invulnerable`, `ignore_symbol` und `no_draw_here`. Neue Passives prüft man im Controller mit `loc.has_passive("...")`.

**Modelle und Texturen:**
- Bei Held, Schurke und Ort gibt es die Felder `model` (z. B. `res://assets/heroes/iron_man/model.glb`) und `texture`.
- Ein gesetztes `model` ersetzt den Puck bzw. wird auf den Ort gesetzt, `texture` landet auf Puck bzw. Plattform.
- Die Ortskarten verwenden den mittleren Bildausschnitt der WebP-Dateien. Die tatsächliche Belegung und die aktuellen Bedrohungen werden in 3D darübergelegt.
- Heldenkarten übernehmen das Porträt aus `TableStyle.PORTRAITS`. Das optionale Feld `art` übersteuert es.

**Eigene Figurenmodelle (.glb):**
- Heldenmodell nach `assets/heroes/<id>/model.glb` legen und im Heldendatensatz eintragen; Schurkenmodelle können weiterhin in `assets/models/` liegen.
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
godot --headless --script res://tests/cards_test.gd
godot --headless --script res://tests/interaction_test.gd
godot --headless --script res://tests/ultron_test.gd
godot --headless --script res://tests/playback_test.gd
godot --headless --script res://tests/sim_test.gd
```

Für einen reproduzierbaren Screenshot in einem grafischen Godot-Fenster kann ein Seed als letztes Argument übergeben werden. Für die Nahansichten ersetze `board` durch `heroes`, `villain` oder `dashboard`.

```bash
godot --script res://tests/screenshot.gd -- spielbrett.png 0 board 26
```
