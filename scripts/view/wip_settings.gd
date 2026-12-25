class_name WipSettings
extends RefCounted
## Experimental improvements of the game feel. Each one can be switched off on its own; the
## ones in OPT_IN start switched off. FEATURES are the play aids (settings page
## "Spielhilfen"), FEEL is how cards, figures and actions feel (page "WIP-Einstellungen").
## The choice is saved in user://wip_settings.cfg. Views ask
## enabled(key) at the moment they act, so a change applies without a restart.
## Tests call use_defaults() so that a player's saved choice never reaches them.
## A retired key (such as "turn_indicator", which once switched the hand-over click,
## the frame and the plate together) is ignored in saved files; never reuse one.

const PATH := "user://wip_settings.cfg"
const SECTION := "wip"

const DISCARD := "discard_mode"
const PLAY_ANIMATION := "play_animation"
const COUNTDOWN := "villain_countdown"
const HAND_PREVIEW := "hand_preview"
const TARGET_HINTS := "target_hints"
const DANGER := "danger_forecast"
const END_WARNING := "end_turn_warning"
const END_BUBBLE := "end_bubble"
const UNDO := "turn_undo"
const MISSION_CELEBRATION := "mission_celebration"
const HERO_SWAP := "hero_swap"
const TURN_FRAME := "turn_frame"
const TURN_PLATE := "turn_plate"
const TABLE_SETUP := "table_setup"
const PAWN_HOP := "pawn_hop"
const KNOCK_OUT := "knock_out_fall"
const FINAL_BLOW := "final_blow"
const THREAT_TEAR := "threat_tear"
const BAM_BLOW := "bam_blow"
const OVERFLOW := "overflow_callout"
const SUMMARY := "match_summary"
const COMIC_END := "comic_end"
const END_IMPACT := "end_impact"
const FAN := "comic_hand"
const ACTION_FLOW := "action_flow"
const CARD_FEEL := "card_feel"
const PAWN_GRAB := "pawn_grab"
const MODEL_PAWNS := "model_pawns"
const HOLO_STAND := "holo_stand"
const STAND_SWING := "stand_swing"
const VILLAIN_MIST := "villain_mist"
const THREAT_STONES := "threat_stones"
const THREAT_FIELDS := "threat_fields"
const THREAT_TILT := "threat_tilt"
const STORY_PLAY := "story_play"
const PLAN_SLAM := "plan_slam"
const TURN_BEAT := "turn_beat"
const TABLE_LIGHT := "table_light"
const TABLE_LIFE := "table_life"
const FOCUS_BLUR := "focus_blur"
const GLASS_WINDOWS := "glass_windows"
const END_SURPRISE := "end_surprise"
const ACTION_BUTTONS := "action_buttons"
const HOLO_HIT := "holo_hit"
const CRISIS_STAGE := "crisis_stage"
const READABLE_LOG := "readable_log"
const GLASS_HUD := "glass_hud"
const SOLID_DECKS := "solid_decks"
const TABLE_PICK := "table_pick"
const HERO_PICK := "hero_pick"
const SYMBOL_PICK := "symbol_pick"
const BOT_PLAYER := "bot_player"

## Play animation speed. "off" shows the old instant play.
const PLAY_FULL := "full"
const PLAY_FAST := "fast"
const PLAY_OFF := "off"
const PLAY_MODES := [PLAY_FULL, PLAY_FAST, PLAY_OFF]
const PLAY_MODE_LABELS := {PLAY_FULL: "Voll", PLAY_FAST: "Schnell", PLAY_OFF: "Aus"}

## The feel of cards, figures and actions, in the order of the settings page.
const FEEL := [
	{"key": CARD_FEEL, "label": "Karten-Feeling",
		"hint": "Runde Ecken, Neigung mit Schimmer, Umdrehen beim Nachziehen."},
	{"key": PAWN_GRAB, "label": "Figuren anfassen",
		"hint": "Anheben, an der Maus schwingen lassen, mit Klack absetzen."},
	{"key": MODEL_PAWNS, "label": "3D-Figuren",
		"hint": "Iron Man, Black Widow und Ultron als 3D-Modelle. Aus: Aufsteller wie bei allen anderen."},
	{"key": HOLO_STAND, "label": "Figuren auf Holo-Podesten",
		"hint": "Ausgeschnittene Figuren ragen aus dem Rahmen, ein Projektor leuchtet sie an. Aus: flache Aufsteller."},
	{"key": STAND_SWING, "label": "Drehung beim Schlag",
		"hint": "Auf dem Holo-Podest holt der Held aus und dreht sich in den Schlag, Getroffene drehen sich weg."},
	{"key": VILLAIN_MIST, "label": "Schurken im Nebel",
		"hint": "Dunkelroter Nebel kriecht um jeden Schurken. So erkennst du ihn sofort, auch wenn er wie ein Held aussieht."},
	{"key": THREAT_STONES, "label": "Symbole als Spielsteine",
		"hint": "Auf Bedrohungen landen 3D-Steine genau auf ihrem Feld."},
	{"key": THREAT_FIELDS, "label": "Symbolfelder anklicken",
		"hint": "Freie Felder leuchten. Ein Klick legt das Symbol sofort hin."},
	{"key": THREAT_TILT, "label": "Bedrohungen schräg hingelegt",
		"hint": "Die Karten liegen leicht gedreht auf ihrem Ort, jede ein wenig anders. Aus: genau gerade."},
	{"key": STORY_PLAY, "label": "Ausspielen mit Schwung",
		"hint": "Die Karte holt aus, dreht sich im Bogen und landet mit Wucht."},
	{"key": ACTION_FLOW, "label": "Aktionen ohne Wartezeit",
		"hint": "Sofort weiterklicken, die letzte Animation läuft dabei zu Ende."},
	{"key": ACTION_BUTTONS, "label": "Aktionsknöpfe mit Gefühl",
		"hint": "Sie heben sich, federn beim Klick, zeigen ihre Ziele und klappen die Auswahl aus."},
	{"key": HOLO_HIT, "label": "Treffer aus Licht",
		"hint": "Das Symbol fliegt vom Knopf ins Ziel, ein Lichtschlag trifft statt Rauch."},
	{"key": CRISIS_STAGE, "label": "Krisenmarker als Ereignis",
		"hint": "Der Tisch wird dunkel, der Name des Angriffs steht riesig da. Ein Klick auf den Helden reicht."},
	{"key": TABLE_PICK, "label": "Auswahl auf dem Tisch",
		"hint": "Schwebende Pfeile zeigen, was du anklicken kannst. Aus: Fenster mit Liste."},
	{"key": HERO_PICK, "label": "Helden als Porträts",
		"hint": "Porträts über der Kartenhand statt einer Namensliste. Die Figur auf dem Tisch geht auch."},
	{"key": SYMBOL_PICK, "label": "Symbole anklicken",
		"hint": "Marker und Symbole erscheinen als Bilder über der Kartenhand statt als Liste."},
	{"key": READABLE_LOG, "label": "Protokoll zum Mitlesen",
		"hint": "Nach Zügen geordnet, mit Bildern und kurzen Sätzen. Das Neueste steht oben."},
	{"key": TURN_BEAT, "label": "Zugbanner im Comic-Takt",
		"hint": "Flammen, Blitze, Bild und Schrift wechseln gemeinsam statt jedes für sich."},
	{"key": PLAN_SLAM, "label": "Schurkenkarte mit Wucht",
		"hint": "Sie schnellt aus dem Deck, dreht sich und schlägt dumpf auf."},
	{"key": TABLE_LIGHT, "label": "Leuchtender Holo-Tisch",
		"hint": "Lichtschein, Kartenschatten, Tiefe und Glanz. Aus spart Leistung."},
	{"key": TABLE_LIFE, "label": "Lebendiger Holo-Tisch",
		"hint": "Der Tisch reagiert auf BAM! und Heldentaten, zeigt den Zugwechsel und startet sichtbar."},
	{"key": FOCUS_BLUR, "label": "Tiefenunschärfe beim Heranfahren",
		"hint": "Nah an einem Ort oder am Schurkenbrett wird alles drumherum weich. Aus spart Leistung."},
	{"key": GLASS_WINDOWS, "label": "Fenster aus Glas",
		"hint": "Fenster für Orte und Bedrohungen, mit schwebenden Spielsteinen und der Karte in 3D. Aus: die blauen Fenster."},
	{"key": GLASS_HUD, "label": "Leiste und Knöpfe aus Glas",
		"hint": "Storyline, Schurke, Aktionen, Zug beenden und Protokoll im neuen Stil. Aus: der blaue Rahmen."},
	{"key": SOLID_DECKS, "label": "Kartenstapel in 3D",
		"hint": "Echte Stapel mit Zahl, die beim Ziehen niedriger werden. Aus: flache Kartenrücken."},
	{"key": END_SURPRISE, "label": "Zugende als Überraschung",
		"hint": "Was ein Ort am Zugende tut, siehst du erst, wenn seine Bedrohung weg ist. Aus: immer sichtbar."},
]

## In the order of the improvement list.
const FEATURES := [
	{"key": DISCARD, "label": "Abwurf-Modus bei Schaden",
		"hint": "Rote Kartenhand, deutlicher Hinweis zum getroffenen Helden, Zähler und K.O.-Warnung."},
	{"key": PLAY_ANIMATION, "label": "Ausspielanimation",
		"hint": "Karte und Symbole fliegen sichtbar. Voll, schnell oder gar nicht."},
	{"key": COUNTDOWN, "label": "Countdown bis zum Schurkenzug",
		"hint": "Leuchtpunkte an der Storyline. Der letzte pulsiert."},
	{"key": HAND_PREVIEW, "label": "Vorschau beim Zeigen auf Handkarten",
		"hint": "Zeigt Symbole dieser Karte plus der vorherigen und markiert erreichbare Ziele."},
	{"key": TARGET_HINTS, "label": "Gültige Ziele hervorheben",
		"hint": "Ziele für übrige Angriffe und Heldentaten leuchten auf dem Brett."},
	{"key": DANGER, "label": "Gefahr vorher zeigen",
		"hint": "Warnsymbol über Helden, die beim kommenden BAM! oder durch einen Ort Schaden nehmen könnten."},
	{"key": END_WARNING, "label": "Warnung beim Zugende",
		"hint": "Fragt nach, wenn noch nutzbare Symbole übrig sind."},
	{"key": END_BUBBLE, "label": "Warnung als Sprechblase",
		"hint": "Die übrigen Symbole stehen direkt über dem Knopf. Aus: Fenster in der Mitte."},
	{"key": UNDO, "label": "Rückgängig im eigenen Zug",
		"hint": "Letzte Aktion zurücknehmen, solange nichts Zufälliges passiert ist (Strg+Z)."},
	{"key": BOT_PLAYER, "label": "Bot spielt mit",
		"hint": "Knopf BOT neben den Heldendecks: Der Bot spielt alle Helden oder nur einzelne, jederzeit an und aus."},
	{"key": MISSION_CELEBRATION, "label": "Erfüllte Missionen feiern",
		"hint": "Auffälliger Hinweis mit der Belohnung im Klartext."},
	{"key": HERO_SWAP, "label": "Heldenwechsel mit Swoosh",
		"hint": "Das Banner fliegt von selbst durch, die Kartenhand wechselt mit Schwung. Aus: Das Banner wartet auf einen Klick."},
	{"key": TURN_FRAME, "label": "Leuchtrahmen um den Bildschirm",
		"hint": "Pulsierender Rahmen in der Farbe des Helden, der am Zug ist."},
	{"key": TURN_PLATE, "label": "Namensschild „… ist am Zug“",
		"hint": "Schild oben in der Mitte. Das Spielbrett macht dafür Platz."},
	{"key": TABLE_SETUP, "label": "Spielaufbau zum Start",
		"hint": "Orte, Marker und Figuren fallen auf den Tisch, dann beginnt der erste Zug. Ein Klick überspringt."},
	{"key": PAWN_HOP, "label": "Figuren ziehen im Bogen",
		"hint": "Kurz abheben, kleiner Bogen, Landung mit leisem Klack. Aus: Sie rutschen flach über den Tisch."},
	{"key": KNOCK_OUT, "label": "K.O. mit Sturz",
		"hint": "Der Held taumelt, kippt um und steht später sichtbar wieder auf. Aus: Er liegt sofort."},
	{"key": BAM_BLOW, "label": "BAM! als Schlag des Schurken",
		"hint": "Der Schurke stampft auf, Getroffene rutschen zurück. Ab dem zweiten BAM! kürzere Lesepause."},
	{"key": THREAT_TEAR, "label": "Besiegte Bedrohungen zerreißen",
		"hint": "Die Karte reißt durch und fliegt vom Brett. Aus: Sie verschwindet einfach."},
	{"key": FINAL_BLOW, "label": "Letzter Treffer in Zeitlupe",
		"hint": "Die Kamera fährt heran, der Schurke fliegt vom Brett. Erst dann kommt der Endbildschirm."},
	{"key": END_IMPACT, "label": "Impact-Bild am Spielende",
		"hint": "Der Schurke knallt in Schwarz-Weiß ins Bild. Enthält helle Blitze, ein Klick überspringt es."},
	{"key": COMIC_END, "label": "Endbildschirm im Comic-Stil",
		"hint": "Sieg und Niederlage im Stil des Zugbanners. Aus: die drei Fenster von früher."},
	{"key": OVERFLOW, "label": "Überlauf erklären",
		"hint": "Der volle Ort wird rot markiert: „Kein Platz mehr – Überlauf“."},
	{"key": SUMMARY, "label": "Auswertung am Spielende",
		"hint": "Grund, Schaden pro Held, Missionen, Dauer und Statistik."},
	{"key": FAN, "label": "Kartenhand im Comic-Stil",
		"hint": "Breiterer Fächer mit klaren Symbolen und Platz für die angehobene Karte. Aus zeigt die klassische Hand."},
]

## Off until the player asks for them.
const OPT_IN := [FAN, TURN_FRAME, TURN_PLATE, MODEL_PAWNS]

## Emits changed(key) after every change, also for changes made in another menu.
class Notifier extends RefCounted:
	signal changed(key: String)

static var notifier := Notifier.new()
## Scripted runs (tests, screenshot tool) start from the defaults and never read or
## overwrite a player's saved choice.
static var persist := not OS.get_cmdline_args().has("--script")
static var _values: Dictionary = {}
static var _loaded := false


static func defaults() -> Dictionary:
	var values := {}
	for feature: Dictionary in FEATURES + FEEL:
		values[feature.key] = feature.key not in OPT_IN
	values[PLAY_ANIMATION] = PLAY_FULL
	return values


static func enabled(key: String) -> bool:
	_ensure_loaded()
	if key == PLAY_ANIMATION:
		return play_mode() != PLAY_OFF
	return bool(_values.get(key, true))


static func play_mode() -> String:
	_ensure_loaded()
	var mode := str(_values.get(PLAY_ANIMATION, PLAY_FULL))
	return mode if mode in PLAY_MODES else PLAY_FULL


static func set_enabled(key: String, on: bool) -> void:
	_ensure_loaded()
	if key == PLAY_ANIMATION:
		set_play_mode(PLAY_FULL if on else PLAY_OFF)
		return
	if not _values.has(key) or bool(_values[key]) == on:
		return
	_values[key] = on
	_changed(key)


static func set_play_mode(mode: String) -> void:
	_ensure_loaded()
	if mode not in PLAY_MODES or play_mode() == mode:
		return
	_values[PLAY_ANIMATION] = mode
	_changed(PLAY_ANIMATION)


static func set_all(on: bool, features := FEATURES + FEEL) -> void:
	_ensure_loaded()
	for feature: Dictionary in features:
		_values[feature.key] = on if feature.key != PLAY_ANIMATION else (PLAY_FULL if on else PLAY_OFF)
	_changed("")


## Tests: use the shipped defaults (or all off), never touch the saved settings.
static func use_defaults(on := true) -> void:
	persist = false
	_loaded = true
	_values = defaults()
	if not on:
		for feature: Dictionary in FEATURES + FEEL:
			_values[feature.key] = false if feature.key != PLAY_ANIMATION else PLAY_OFF


static func load_values(path: String = PATH) -> Dictionary:
	var values := defaults()
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return values
	for key in values:
		var saved: Variant = config.get_value(SECTION, key, values[key])
		if key == PLAY_ANIMATION:
			values[key] = str(saved) if str(saved) in PLAY_MODES else PLAY_FULL
		else:
			values[key] = bool(saved)
	return values


static func save_values(values: Dictionary, path: String = PATH) -> Error:
	var config := ConfigFile.new()
	for key in values:
		config.set_value(SECTION, key, values[key])
	return config.save(path)


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_values = load_values() if persist else defaults()


static func _changed(key: String) -> void:
	if persist and save_values(_values) != OK:
		push_warning("WIP-Einstellungen konnten nicht gespeichert werden.")
	notifier.changed.emit(key)
