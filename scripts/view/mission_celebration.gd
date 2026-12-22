class_name MissionCelebration
extends Control
## WIP mission celebration (WipSettings.MISSION_CELEBRATION): a large comic burst in
## the mission's colour with "MISSION ERFÜLLT!", the mission's name and its reward in
## plain words. Closes by itself after DURATION or on a click, Space or Escape; the
## playback waits for it.

const DURATION := 3.1
## The game goes on meanwhile (ActionLanes): the table stays brighter, and the next click
## reaches its target and closes the celebration on the way.
var passive := false
const INK := Color("#090f20")
var title_text := "MISSION ERFÜLLT!"
var accent := TableStyle.GOLD
var token: Texture2D
var _elapsed := 0.0
var _closing := -1.0
var _name: Label
var _reward: Label
var _panel: PanelContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE if passive else Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = 90


## mission: the scenario mission ({"name", "counter"}); reward in plain words.
func celebrate(mission: Dictionary, reward: String, color: Color, icon: Texture2D) -> void:
	accent = color
	token = icon
	_panel = PanelContainer.new()
	var style := HudSkin.panel("panel_dark")
	style.set_content_margin_all(20)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(column)
	_name = TableStyle.title(str(mission.get("name", "")).to_upper(), 34, color.lightened(0.35))
	_name.add_theme_font_override("font", HudSkin.italic)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_name)
	var heading := TableStyle.title("BELOHNUNG", 20, TableStyle.GOLD)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.visible = not reward.is_empty()
	column.add_child(heading)
	_reward = TableStyle.title(reward, 26)
	_reward.add_theme_font_override("font", TableStyle.body_font)
	_reward.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reward.custom_minimum_size.x = 560
	_reward.visible = not reward.is_empty()
	column.add_child(_reward)
	resized.connect(_place)
	_place.call_deferred()


func close() -> void:
	if _closing < 0.0:
		_closing = 0.0


func finished() -> bool:
	return _closing >= 0.22


func _place() -> void:
	if _panel == null:
		return
	_panel.reset_size()
	_panel.position = Vector2((size.x - _panel.size.x) * 0.5, size.y * 0.5 + 40.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		accept_event()
		close()


func _input(event: InputEvent) -> void:
	if passive and event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		close()
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ESCAPE, KEY_ENTER]:
		get_viewport().set_input_as_handled()
		close()


func _process(delta: float) -> void:
	_elapsed += delta
	if _closing >= 0.0:
		_closing += delta
	elif _elapsed >= DURATION:
		close()
	var fade := 1.0 - clampf(_closing / 0.22, 0.0, 1.0) if _closing >= 0.0 else 1.0
	modulate.a = fade * smoothstep(0.0, 0.12, _elapsed)
	if _panel != null:
		var rise := 1.0 - pow(1.0 - clampf((_elapsed - 0.18) / 0.3, 0.0, 1.0), 3.0)
		_panel.modulate.a = rise
	queue_redraw()


func _poly(points: Array, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), tint)


func _draw() -> void:
	var pop := 1.0 - pow(1.0 - clampf(_elapsed / 0.28, 0.0, 1.0), 4.0)
	var k := minf(size.x / 1536.0, size.y / 860.0) * (0.75 + 0.25 * pop + 0.04 * sin(PI * clampf(_elapsed / 0.5, 0, 1)))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.03, 0.08, 0.28 if passive else 0.5))
	var center := size * Vector2(0.5, 0.4)
	draw_set_transform(center, -0.04, Vector2.ONE * k)
	# Rays turning slowly behind the burst.
	for i in 18:
		var a := TAU * i / 18.0 + _elapsed * 0.35
		var spread := 0.09
		var long := 620.0 + 90.0 * sin(i * 2.3)
		_poly([Vector2.ZERO, Vector2.RIGHT.rotated(a - spread) * long, Vector2.RIGHT.rotated(a + spread) * long],
			Color(accent, 0.34) if i % 2 else Color(TableStyle.PAPER, 0.14))
	var burst := PackedVector2Array()
	for i in 28:
		var r := (300.0 if i % 2 == 0 else 220.0) * (1.0 + 0.03 * sin(_elapsed * 6.0 + i))
		burst.append(Vector2.RIGHT.rotated(TAU * i / 28.0) * Vector2(r * 1.55, r * 0.62))
	var rim := PackedVector2Array()
	for p in burst:
		rim.append(p * 1.06)
	draw_colored_polygon(rim, INK)
	draw_colored_polygon(burst, Color.WHITE)
	var inner := PackedVector2Array()
	for p in burst:
		inner.append(p * 0.93)
	draw_colored_polygon(inner, accent)
	var font := TableStyle.display_font
	var fs := 108
	var width := font.get_string_size(title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if width > 700.0:
		fs = int(fs * 700.0 / width)
		width = font.get_string_size(title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	# Token and title side by side, centred together.
	var side := 130.0 if token != null else 0.0
	var gap := 34.0 if token != null else 0.0
	var left := -(side + gap + width) * 0.5
	var at := Vector2(left + side + gap, fs * 0.34)
	draw_string_outline(font, at, title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 16, INK)
	draw_string(font, at, title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	if token != null:
		var spot := Vector2(left, -side * 0.5)
		draw_circle(spot + Vector2.ONE * side * 0.5, side * 0.6, INK, true, -1.0, true)
		draw_texture_rect(token, Rect2(spot, Vector2.ONE * side), false)
	draw_set_transform(Vector2.ZERO)
