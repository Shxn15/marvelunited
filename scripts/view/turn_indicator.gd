class_name TurnIndicator
extends Control
## Two opt-in reminders of whose turn it is, each with its own switch and off by default:
## a softly glowing frame in the hero's colour around the screen (WipSettings.TURN_FRAME)
## and a name plate at the top centre, "IRON MAN IST AM ZUG" (WipSettings.TURN_PLATE).
## Both are hidden during the villain's turn.

## Height the plate takes below the top rail; the board keeps clear of it while it is on.
const PLATE_SPACE := 60.0

var hero: HeroState
var _plate: PanelContainer
var _portrait_slot: Control
var _name: Label
var _framed := false
var _time := 0.0


func build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate = PanelContainer.new()
	var style := HudSkin.panel("panel_dark")
	style.set_content_margin_all(7)
	style.content_margin_left = 14
	style.content_margin_right = 22
	_plate.add_theme_stylebox_override("panel", style)
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_plate)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.add_child(row)
	_portrait_slot = Control.new()
	_portrait_slot.custom_minimum_size = Vector2(42, 42)
	_portrait_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_portrait_slot)
	_name = TableStyle.title("", 28)
	_name.add_theme_font_override("font", HudSkin.italic)
	_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_name)
	var turn := TableStyle.title("IST AM ZUG", 24, TableStyle.PAPER)
	turn.add_theme_font_override("font", HudSkin.heading)
	turn.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(turn)
	resized.connect(_place)
	hide()


func refresh(game: GameController) -> void:
	var active := game.active_hero()
	_framed = WipSettings.enabled(WipSettings.TURN_FRAME)
	_plate.visible = WipSettings.enabled(WipSettings.TURN_PLATE)
	var on := (_framed or _plate.visible) and not game.game_over and active != null \
		and game.phase in [GameController.Phase.HERO_PLAY, GameController.Phase.HERO_ACTIONS]
	visible = on
	queue_redraw()
	if not on:
		hero = null
		return
	if active != hero:
		hero = active
		for child in _portrait_slot.get_children():
			child.queue_free()
		var portrait := HudSkin.Portrait.new(hero.id, hero.warm_frame)
		portrait.scale = Vector2.ONE * 0.54
		_portrait_slot.add_child(portrait)
		_name.text = hero.name.to_upper()
		if game.chaos.seats != 0:
			_name.text += "  ·  P%d" % (1 + posmod(hero.index + game.chaos.seats, game.heroes.size()))
		_name.add_theme_color_override("font_color", hero.color.lightened(0.3))
	_place.call_deferred()


func _place() -> void:
	_plate.reset_size()
	_plate.position = Vector2(roundf((size.x - _plate.size.x) * 0.5), Hud.TOP_H + 2.0)


func _process(delta: float) -> void:
	if visible and _framed:
		_time += delta
		queue_redraw()


func _draw() -> void:
	if hero == null or not _framed:
		return
	var pulse := 0.8 + 0.2 * sin(_time * 2.1)
	for i in 6:
		var inset := 2.0 + i * 3.5
		var alpha := (0.85 - i * 0.14) * pulse
		draw_rect(Rect2(Vector2.ONE * inset, size - Vector2.ONE * inset * 2.0), Color(hero.color, alpha), false, 4.0)
