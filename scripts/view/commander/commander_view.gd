class_name CommanderView
extends Control
## Commander mode on the table: at the right edge the two supporting cards on display with the way
## to draw instead, at the left edge the Battle Plans, which light up when they do something. A card
## grows below the pointer to be read.

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const HELPERS := Vector2(322, 336)
const CARD := Vector2(134, 191)
const PLANS := Vector2(250, 122)
const PLAN := Vector2(106, 69)
const LARGE := 2.05
const DIM := Color(0.45, 0.50, 0.58)

var _game: GameController
var _side := Control.new()
var _left := Control.new()
var _note: Label
var _count: Label
var _draw := Button.new()
var _cards: Array[Button] = []
var _shown: Array = []
var _plates := {}
## Where the cards lay that have left the display, for their way into the storyline.
var _places := {}


func _init() -> void:
	name = "CommanderView"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)


func build(game: GameController) -> void:
	_game = game
	for part: Control in [_side, _left]:
		part.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(part)
	_side.name = "Helpers"
	_side.set_anchors_preset(PRESET_TOP_RIGHT)
	_side.position = Vector2(size.x - HELPERS.x - 14, 268)
	_side.offset_left = -HELPERS.x - 14
	_side.offset_top = 268
	_side.add_child(GlassPane.new(Rect2(Vector2.ZERO, HELPERS), {"corner": 15.0, "reach": 40.0, "solid": 0.92}))
	Kit.lettering(_side, "HELFER", Vector2(18, 10), 25)
	_note = Kit.lettering(_side, "", Vector2(100, 14), 17, Kit.GOLD, 1)
	_count = Kit.lettering(_side, "", Vector2(18, 298), 16, Kit.SOFT, 1)
	_draw.name = "Draw"
	_draw.text = "KARTE ZIEHEN"
	_draw.position = Vector2(150, 288)
	_draw.size = Vector2(154, 38)
	_draw.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_side.add_child(_draw)
	GlassKey.dress(_draw, 20)
	TapFeel.give(_draw, Vector2(0, -3))
	_draw.pressed.connect(_answer.bind(-1))
	if game.commander.plans.is_empty():
		return
	_left.name = "Plans"
	_left.position = Vector2(14, 560)
	_left.add_child(GlassPane.new(Rect2(Vector2.ZERO, PLANS), {"corner": 13.0, "reach": 34.0, "solid": 0.86}))
	Kit.lettering(_left, "KAMPFPLÄNE" if game.commander.plans.size() > 1 else "KAMPFPLAN", Vector2(16, 8), 20)
	for i in game.commander.plans.size():
		_plates[game.commander.plans[i]] = _plan(game.commander.plans[i], Vector2(16 + i * 114, 40))


func _plan(id: String, at: Vector2) -> Control:
	var plan: Dictionary = BattlePlans.all()[id]
	var plate := Control.new()
	plate.name = id
	plate.position = at
	plate.size = PLAN
	plate.mouse_filter = MOUSE_FILTER_STOP
	plate.tooltip_text = str(plan.text)
	_left.add_child(plate)
	var rim := _rim(plate, PLAN)
	rim.hide()
	HudSkin.picture(plate, load(plan.art), Rect2(Vector2.ZERO, PLAN))
	plate.pivot_offset = Vector2(0, PLAN.y)
	_grow(plate, LARGE + 0.4)
	return plate


static func _rim(parent: Control, dim: Vector2) -> Panel:
	var rim := Panel.new()
	rim.name = "Rim"
	rim.mouse_filter = MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(TableStyle.GOLD, 0.9)
	style.set_corner_radius_all(9)
	style.shadow_color = Color(1.0, 0.69, 0.12, 0.5)
	style.shadow_size = 12
	rim.add_theme_stylebox_override("panel", style)
	rim.position = -Vector2.ONE * 3.0
	rim.size = dim + Vector2.ONE * 6.0
	parent.add_child(rim)
	return rim


## Whoever looks at a small card sees it large.
static func _grow(card: Control, factor: float) -> void:
	var turn := func(on: bool) -> void:
		card.z_index = 30 if on else 0
		if card.has_meta("motion"):
			card.get_meta("motion").kill()
		var motion := card.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		card.set_meta("motion", motion)
		motion.tween_property(card, "scale", Vector2.ONE * (factor if on else 1.0), 0.16)
	card.mouse_entered.connect(turn.bind(true))
	card.mouse_exited.connect(turn.bind(false))


## True while the question at the start of the turn is asked here.
func present(game: GameController) -> bool:
	_game = game
	var asked: bool = not game.waiting and game.pending.get("kind", "") == CommanderMode.KIND
	var c := game.commander
	if _shown != c.display:
		_lay(c.display)
	for i in _cards.size():
		_cards[i].disabled = not asked or game.locked()
		_cards[i].modulate = Color.WHITE if asked else DIM
		_cards[i].get_node("Rim").visible = asked
		_cards[i].mouse_default_cursor_shape = CURSOR_POINTING_HAND if asked else CURSOR_ARROW
	_draw.visible = asked and game.pending.options.any(func(option: Dictionary) -> bool: return option.value is int and option.value < 0)
	_draw.disabled = game.locked()
	_say("STATT ZU ZIEHEN" if asked else "NACH DEM SCHURKEN: EIGENE KARTE" if c.after_villain and not c.display.is_empty() else "")
	_count.text = "NOCH %d IM STAPEL" % c.deck.size() if not c.deck.is_empty() else "STAPEL LEER"
	_left.visible = game.phase != GameController.Phase.VILLAIN or not game.pending.is_empty()
	for id: String in _plates:
		var works := BattlePlans.works(game, id)
		_plates[id].get_node("Rim").visible = works
		_plates[id].modulate = Color.WHITE if works else Color(0.80, 0.84, 0.90)
	return asked


func _say(text: String) -> void:
	_note.text = text
	_note.add_theme_font_size_override("font_size", TableStyle.fit(text, _note.get_theme_font("font"), 17, 204.0))
	_note.reset_size()


func _lay(display: Array) -> void:
	var known := _shown
	_shown = display.duplicate()
	for card: Button in _cards:
		_places[card.get_meta("card")] = Rect2(card.global_position, CARD)
		_side.remove_child(card)
		card.queue_free()
	_cards.clear()
	for i in display.size():
		var card: HeroCard = display[i]
		var button := Button.new()
		button.name = "Card%d" % i
		button.focus_mode = FOCUS_NONE
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		button.position = Vector2(18 + i * 152, 52)
		button.size = CARD
		button.pivot_offset = Vector2(CARD.x if i == 1 else CARD.x * 0.9, CARD.y * 0.45)
		button.set_meta("card", card)
		_side.add_child(button)
		_rim(button, CARD)
		var front := ActionArt.front(card)
		HudSkin.picture(button, front if front != null else TableStyle.portrait(card.owner_id), Rect2(Vector2.ZERO, CARD))
		_grow(button, LARGE)
		button.pressed.connect(_answer.bind(i))
		_cards.append(button)
		if card not in known and is_inside_tree():
			TapFeel.arrive(button, Vector2(60, 0), 0.9, 0.06 * i)
	for card: Button in _cards:
		_side.move_child(card, -1)


func _answer(value: int) -> void:
	if _game.pending.get("kind", "") != CommanderMode.KIND:
		return
	for k in _game.pending.options.size():
		if int(_game.pending.options[k].value) == value:
			_game.resolve_choice(k)
			return


## The bot shows what it is about to choose.
func point(option: int) -> void:
	var value := int(_game.pending.options[option].value)
	HudSkin.light(_draw if value < 0 else _cards[value])


## Where a supporting card starts its way into the storyline.
func place_of(card: HeroCard) -> Rect2:
	return _places.get(card, Rect2(_side.global_position + Vector2(18, 52), CARD))
