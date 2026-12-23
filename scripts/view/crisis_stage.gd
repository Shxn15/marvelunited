class_name CrisisStage
extends Control
## WIP "Krisenmarker als Ereignis" (WipSettings.CRISIS_STAGE): who takes a crisis token is no
## list in a window. The table darkens, the name of the attack stands large in the middle, below
## it what happens and the heroes to click. The token then flies to the chosen hero. The rules
## have the answer at once; what still moves afterwards is only a picture and blocks nothing.

static var studio_profile := preload("res://design/studio.tres")
const RED := Color("#ff4a3d")
const DIM := Color(0.05, 0.0, 0.02, 0.74)
const TOKEN := preload("res://assets/textures/tokens/crisis.svg")
const FACE := 1.75
const CELL := Vector2(186, 226)

## A request is on show and waits for a click.
var open := false
var _request := {}
var _game: GameController
var _dim: ColorRect
var _stage: Control
var _token: TextureRect
var _heroes: Array[Button] = []
var _fade: Tween


func build() -> void:
	name = "CrisisStage"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 40
	_dim = ColorRect.new()
	_dim.color = DIM
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)
	hide()


## True while it asks in place of the option list.
func present(game: GameController) -> bool:
	var next := game.pending
	if game.waiting or not next.has("crisis") or not WipSettings.enabled(WipSettings.CRISIS_STAGE):
		if open:
			_close(0.12)
		return false
	if open and is_same(_request, next):
		return true
	_game = game
	_request = next
	open = true
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_build_stage()
	show()
	_enter()
	return true


## "Encephalo-Ray · Wer erhält …?" names the attack; without a name the played villain card does.
func _headline() -> PackedStringArray:
	var parts := str(_request.prompt).split(" · ")
	if parts.size() > 1:
		return PackedStringArray([parts[0], parts[1]])
	var card := _villain_card()
	return PackedStringArray([card.name if card != null else "Krise", str(_request.prompt)])


func _villain_card() -> MasterPlanCard:
	if _game.phase != GameController.Phase.VILLAIN or _game.storyline.is_empty():
		return null
	var entry: Dictionary = _game.storyline.back()
	return entry.card as MasterPlanCard if entry.get("type") == "villain" and not entry.get("facedown", false) else null


func _build_stage() -> void:
	if _stage != null:
		_stage.queue_free()
	_heroes.clear()
	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_stage)
	var middle := size.x * 0.5
	var lines := _headline()
	var card := _villain_card()
	var about := card.special_text if card != null and card.name == lines[0] else ""
	var top := size.y * 0.5 - 312.0
	_token = HudSkin.picture(_stage, TOKEN, Rect2(middle - 44, top, 88, 88))
	_token.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_token.pivot_offset = Vector2(44, 44)
	var head := _line(lines[0].to_upper(), top + 88, 78, 68, HudSkin.PAPER, HudSkin.italic)
	head.name = "Attack"
	head.add_theme_color_override("font_shadow_color", Color(RED, 0.85))
	head.add_theme_constant_override("shadow_offset_x", 4)
	head.add_theme_constant_override("shadow_offset_y", 4)
	_line(lines[1], top + 170, 36, 27, TableStyle.GOLD, HudSkin.heading).name = "Question"
	var row := top + 226.0
	if not about.is_empty():
		var text := Label.new()
		text.name = "About"
		text.text = about
		text.add_theme_font_override("font", TableStyle.plain_font())
		text.add_theme_font_size_override("font_size", 20)
		text.add_theme_color_override("font_color", TableStyle.PAPER)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text.custom_minimum_size.x = 760
		_stage.add_child(text)
		text.size = Vector2(760, 0)
		text.reset_size()
		text.position = Vector2(middle - 380, row - 10)
		row += text.size.y + 14.0
	var options: Array = _request.options
	for i in options.size():
		var x := middle + (float(i) - options.size() * 0.5) * (CELL.x + 14.0) + 7.0
		_heroes.append(_hero(i, options[i].value, Vector2(x, row)))


func _line(text: String, y: float, height: float, fs: int, color: Color, font: Font) -> Label:
	var label := HudSkin.label(_stage, text, Rect2(60, y, size.x - 120, height), fs, color, font)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _hero(index: int, hero: HeroState, at: Vector2) -> Button:
	var button := Button.new()
	button.name = "Hero%d" % index
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.position = at
	button.size = CELL
	_stage.add_child(button)
	var glow := Panel.new()
	var light := StyleBoxFlat.new()
	light.bg_color = Color(RED, 0.5)
	light.set_corner_radius_all(26)
	light.shadow_color = Color(RED, 0.6)
	light.shadow_size = 26
	glow.add_theme_stylebox_override("panel", light)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.position = Vector2(CELL.x * 0.5 - 56, 18)
	glow.size = Vector2(112, 112)
	glow.modulate.a = 0.0
	glow.name = "Glow"
	button.add_child(glow)
	var face := HudSkin.Portrait.new(hero.id, true)
	face.scale = Vector2.ONE * FACE
	face.position = Vector2((CELL.x - 78 * FACE) * 0.5, 6)
	button.add_child(face)
	HudSkin.label(button, hero.name.to_upper(), Rect2(0, 146, CELL.x, 32), 24, HudSkin.PAPER, HudSkin.italic) \
		.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# What this hero carries already decides the choice.
	var count := int(_game.crisis_tokens.get(hero, 0))
	var icon := HudSkin.picture(button, TOKEN, Rect2(CELL.x * 0.5 - 34, 182, 30, 30))
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var number := HudSkin.label(button, "×%d" % count, Rect2(CELL.x * 0.5 + 2, 180, 50, 32), 23, TableStyle.GOLD, HudSkin.count_font)
	number.name = "Count"
	button.mouse_entered.connect(func() -> void: _light(glow, 1.0))
	button.mouse_exited.connect(func() -> void: _light(glow, 0.0))
	TapFeel.give(button, Vector2(0, -9), 1.1)
	button.pressed.connect(_choose.bind(index))
	return button


func _light(glow: Control, to: float) -> void:
	if open:
		glow.create_tween().tween_property(glow, "modulate:a", to, 0.12)


func _enter() -> void:
	if _fade != null:
		_fade.kill()
	modulate.a = 1.0
	_dim.modulate.a = 0.0
	_fade = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_fade.tween_property(_dim, "modulate:a", 1.0, 0.22)
	_drop_in(_token, Vector2(0, -60), 1.8, 0.0)
	_drop_in(_stage.get_node("Attack"), Vector2.ZERO, 1.35, 0.06)
	_drop_in(_stage.get_node("Question"), Vector2(0, 16), 1.0, 0.14)
	if _stage.has_node("About"):
		_drop_in(_stage.get_node("About"), Vector2(0, 16), 1.0, 0.18)
	for i in _heroes.size():
		_drop_in(_heroes[i], Vector2(0, 46), 0.9, 0.18 + 0.05 * i)


func _drop_in(node: Control, from: Vector2, size_from: float, wait: float) -> void:
	node.modulate.a = 0.0
	node.offset_transform_enabled = true
	node.offset_transform_visual_only = true
	node.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	node.offset_transform_position = from
	node.offset_transform_scale = Vector2.ONE * size_from
	var tween := node.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "offset_transform_position", Vector2.ZERO, 0.26).set_delay(wait)
	tween.tween_property(node, "offset_transform_scale", Vector2.ONE, 0.26).set_delay(wait)
	tween.tween_property(node, "modulate:a", 1.0, 0.14).set_delay(wait).set_trans(Tween.TRANS_LINEAR)
	# TapFeel goes on from here on a button that is entered while it still arrives.
	node.set_meta("tap", tween)


func _choose(index: int) -> void:
	if not open or not is_same(_request, _game.pending) or _game.waiting:
		return
	_throw(index)
	_game.resolve_choice(index)


## The token flies to the hero, who takes it with a flash; the others step back.
func _throw(index: int) -> void:
	open = false
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var chosen := _heroes[index]
	for button in _heroes:
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if button != chosen:
			button.create_tween().tween_property(button, "modulate:a", 0.25, 0.12)
	chosen.modulate.a = 1.0
	var from := _token.position
	var to := chosen.position + Vector2(CELL.x * 0.5, 74) - _token.size * 0.5
	var fly := func(t: float) -> void:
		_token.position = from.lerp(to, t) + Vector2(signf(to.x - from.x + 0.01) * 70.0, -26.0) * sin(PI * t)
		_token.scale = Vector2.ONE * lerpf(1.25, 0.8, t)
		_token.rotation = TAU * t
	var number: Label = chosen.get_node("Count")
	var tween := _token.create_tween()
	tween.tween_method(fly, 0.0, 1.0, studio_profile.krise_flug).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		_token.hide()
		number.text = "×%d" % (int(number.text.trim_prefix("×")) + int(_request.crisis))
		chosen.modulate = Color(1.7, 1.25, 1.2)
		chosen.create_tween().tween_property(chosen, "modulate", Color.WHITE, 0.2)
		_close(0.22, 0.12))


func _close(time: float, wait := 0.0) -> void:
	open = false
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", 0.0, time).set_delay(wait)
	_fade.tween_callback(hide)
