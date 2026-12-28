class_name RulesBoard
extends Control
## How hard the match gets and what else holds: four levels and the additional rules, on the board of
## the selection. A click changes the settings at once; what a rule does is told beside the team
## (`told`), and its printed card can be looked at.

signal changed(settings: Dictionary)
signal told(title: String, text: String)

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const Rules := preload("res://scripts/core/match_challenges.gd")
const SHADER := preload("res://scripts/view/menu/menu_entry.gdshader")
const LEVEL_TEXT := ["Alle Karten bleiben im Deck.", "Jeder Held gibt die Karte mit 1 Joker ab.", "Jeder Held gibt die Karte mit 2 Jokern ab.", "Jeder Held gibt beide Jokerkarten ab."]
## Rule, caption, title, what it does, picture, printed card, levels (as shown and as saved).
const RULES := [
	["plan_b", "PLAN B", "PLAN B", "Nur mit den drei Basismissionen. Besiegt 12 Handlanger, rettet 12 Zivilisten und beseitigt 6 Bedrohungen, dann gewinnt ihr sofort.", "rocket", "challenges/plan_b.webp"],
	["endangered_locations", "GEFÄHRDETE|ORTE", "GEFÄHRDETE ORTE", "Jeder Held wählt zu Beginn einen eigenen Ort. Läuft er über, erleidet der Held 1 Schaden, egal wo er gerade steht.", "okoye", "challenges/endangered_locations.webp"],
	["secret_identity", "GEHEIM-|IDENTITÄT", "GEHEIMIDENTITÄT", "Sieht ein Journalist deine Aktion, bekommst du 1 Foto pro Zug, außer bei Bewegung. Mit einer Heldentat versetzt du ihn. Bei 3 Fotos erleidest du 1 Schaden und spielst die nächste Karte verdeckt.", "ghost_spider", "challenges/secret_identity.webp"],
	["deadpool_chaos", "DEADPOOL-|CHAOS", "DEADPOOL-CHAOS", "Endet ein Zug bei Deadpool, zieht er weiter und ihr zieht eine Chaoskarte. Das gilt auch für den Schurken.", "deadpool_hero", "challenges/deadpool_chaos.webp"],
	["equipment", "AUS-|RÜSTUNG", "AUSRÜSTUNG", "Peni Parker, Scarlet Spider, Spider-Punk und Superior Spider-Man geben ihre Karte mit 2 Jokern ab und bekommen dafür Ausrüstung. Benutzt eine Karte in eurem Zug, danach liegt sie verdeckt. 1 Aktionsmarker lädt sie zu Beginn eures Zugs wieder auf.", "scarlet_spider", "res://assets/heroes/scarlet_spider/equipment/1.webp"],
	["solo", "S.H.I.E.L.D.|SOLO", "S.H.I.E.L.D. SOLO", "Ein Spieler führt drei Helden mit einem gemeinsamen Deck und fünf Karten Starthand. Wird ein Held K.O., ist die Partie verloren.", "nick_fury", ""],
	["super_villain", "SUPER|VILLAIN", "SUPER VILLAIN", "Einer von euch spielt den Schurken. Er spielt seine Masterpläne aus der Hand und hat 3 Schurkenkarten, die Helden bekommen Aktionsmarker und je 1 Heldenkarte. 11 Schurken können mitspielen. Nur in einer freien Partie.", "morlun", ""],
	["sentinel", "SENTINEL", "SENTINEL", "Ein Jäger reagiert auf jede gespielte Heldenkarte. Erst unter Druck ist er verwundbar.", "res://assets/textures/sentinels/back.webp", "sentinels/challenge%d.webp", ["I", "II", "III"], [1, 2, 3]],
	["takeover", "TAKEOVER", "TAKEOVER", "Überzählige Handlanger und Zivilisten kommen auf eine Karte mit 9 Feldern, brutal mit 6. Ist das letzte Feld belegt, verliert ihr.", "super_skrull", "", ["9", "6"], [9, 6]],
]
const TAKEOVER_PRINTS := ["challenges/takeover.jpg", "challenges/brutal_takeover.jpg"]

var settings := {}
var _plates: Array[Button] = []
var _tiles: Array[RuleTile] = []
var _print: Control


## `without`: rules that are not offered here.
func _init(without := []) -> void:
	name = "RulesBoard"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(1544, 448)
	for i in Rules.LEVELS.size():
		_plates.append(_plate(i, Rect2(i * 389.0, 0, 377, 82)))
	var offered := RULES.filter(func(rule: Array) -> bool: return rule[0] not in without)
	var step := 1555.4 / offered.size()
	for i in offered.size():
		var rule: Array = offered[i]
		var art: Texture2D = load(rule[4]) if str(rule[4]).begins_with("res://") else TableStyle.portrait(rule[4])
		var tile := RuleTile.new(rule[0], art, rule[1], rule[6] if rule.size() > 6 else [], Rect2(i * step, 102, step - 11.4, 346))
		add_child(tile)
		tile.looked.connect(func() -> void: told.emit(rule[2], rule[3]))
		tile.toggled.connect(_hold.bind(rule))
		tile.print_wanted.connect(_show_print.bind(rule, tile))
		_tiles.append(tile)


func _plate(index: int, rect: Rect2) -> Button:
	var plate := Button.new()
	plate.name = str(Rules.LEVELS[index]).capitalize()
	plate.focus_mode = Control.FOCUS_NONE
	plate.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		plate.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	plate.position = rect.position
	plate.size = rect.size
	add_child(plate)
	var glass := ColorRect.new()
	glass.name = "Glass"
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.material = Kit.paint(SHADER, {"dim": rect.size})
	glass.position = -Vector2.ONE * 24.0
	glass.size = rect.size + Vector2.ONE * 48.0
	plate.add_child(glass)
	var words := Kit.lettering(plate, str(Rules.TITLES[index]).to_upper(), Vector2(50, 0), 44)
	words.name = "Words"
	words.position.y = (rect.size.y - words.size.y) * 0.5 - 1.0
	var bars := Control.new()
	bars.name = "Bars"
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars.position = Vector2(rect.size.x - 112.0, rect.size.y * 0.5 - 11.0)
	bars.draw.connect(func() -> void:
		var on := _level() == index
		for j in 4:
			var x := j * 20.0
			var tone := Color(MenuEntry.INK, 1.0 if j <= index else 0.22) if on else LobbyKit.GOLD if j <= index else Color(0.55, 0.72, 0.88, 0.22)
			bars.draw_colored_polygon(PackedVector2Array([Vector2(x + 6.6, 0), Vector2(x + 20.6, 0), Vector2(x + 14.0, 22), Vector2(x, 22)]), tone))
	plate.add_child(bars)
	plate.pressed.connect(func() -> void:
		settings["difficulty"] = Rules.LEVELS[index]
		show_settings(settings)
		changed.emit(settings))
	plate.mouse_entered.connect(func() -> void:
		glass.modulate = Color(1.25, 1.2, 1.1)
		told.emit(str(Rules.TITLES[index]).to_upper(), LEVEL_TEXT[index]))
	plate.mouse_exited.connect(func() -> void: glass.modulate = Color.WHITE)
	return plate


func _level() -> int:
	return maxi(0, Rules.LEVELS.find(settings.get("difficulty", "standard")))


func show_settings(values: Dictionary) -> void:
	settings = values
	var here := _level()
	for i in _plates.size():
		var on := i == here
		var paint := (_plates[i].get_node("Glass") as ColorRect).material as ShaderMaterial
		var hot := MenuEntry.HOT if on else MenuEntry.SKY
		paint.set_shader_parameter("pick", 1.0 if on else 0.0)
		paint.set_shader_parameter("hot", Vector3(hot.r, hot.g, hot.b))
		(_plates[i].get_node("Words") as Label).add_theme_color_override("font_color", MenuEntry.INK if on else Kit.PAPER)
		(_plates[i].get_node("Bars") as Control).queue_redraw()
	for tile in _tiles:
		var rule: Array = _rule(tile.rule)
		var value: Variant = settings.get(tile.rule, 0)
		tile.hold(rule[7].find(int(value)) + 1 if rule.size() > 7 else int(holds(value)))


static func _rule(id: String) -> Array:
	return RULES.filter(func(rule: Array) -> bool: return rule[0] == id)[0]


func _hold(level: int, rule: Array) -> void:
	settings[rule[0]] = (0 if level == 0 else rule[7][level - 1]) if rule.size() > 7 else level > 0
	show_settings(settings)
	changed.emit(settings)


static func holds(value: Variant) -> bool:
	return bool(value) if not value is Dictionary else not value.is_empty()


## Of these settings: how many additional rules hold.
static func active(values: Dictionary) -> int:
	return RULES.filter(func(rule: Array) -> bool: return holds(values.get(rule[0], 0))).size()


## Short, for the key that opens the board.
static func summary(values: Dictionary) -> String:
	var more := active(values)
	return str(Rules.TITLES[maxi(0, Rules.LEVELS.find(values.get("difficulty", "standard")))]).to_upper() + ("  +%d" % more if more > 0 else "")


## The printed card, as large as the window allows. A click or Esc puts it away.
func _show_print(rule: Array, tile: RuleTile) -> void:
	var path: String = rule[5]
	if rule.size() > 6:
		path = path % maxi(1, tile.level) if path.contains("%d") else TAKEOVER_PRINTS[maxi(0, tile.level - 1)]
	if path.is_empty() or is_instance_valid(_print):
		return
	_print = Control.new()
	_print.name = "Print"
	_print.top_level = true
	_print.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_print)
	_print.size = get_viewport_rect().size
	var shade := ColorRect.new()
	shade.color = Color("#020b1ae6")
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.size = _print.size
	_print.add_child(shade)
	var picture := HudSkin.picture(_print, load(path if path.begins_with("res://") else "res://assets/textures/" + path), Rect2(Vector2(0, 40), _print.size - Vector2(0, 80)))
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_print.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			put_away())


## Whether a printed card was open and is put away now.
func put_away() -> bool:
	if not is_instance_valid(_print):
		return false
	_print.queue_free()
	_print = null
	return true
