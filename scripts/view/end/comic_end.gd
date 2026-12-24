class_name ComicEnd
extends Control
## WIP: the end of a match in the style of the turn banner. The winner's colour lies over the
## table, his banner carries the result; the heroes stand in slanted bays, the numbers of the
## match and the career beside them. After a victory the flames shatter the villain's picture.
## Nothing stands still afterwards: flames, wind and light go on, the heroes breathe.
##
## EndScreen creates it hidden, fills in the career and wires the buttons; play() starts it.

const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
const Parts := preload("res://scripts/view/end/end_parts.gd")
const Art := preload("res://scripts/view/turn/turn_art.gd")
const PLATE := preload("res://scripts/view/end/end_plate.gdshader")
const HERO := preload("res://scripts/view/end/end_hero.gdshader")
const BACKDROP := preload("res://scripts/view/end/end_backdrop.gdshader")
const GOLD := Color("#ffd05a")
const SLANT := 0.2
const GAP := 12.0
## Room for the team, and the numbers beside it: left and right change sides with the winner.
const TEAM := Rect2(48, 352, 810, 330)
const TEAM_WON := 656.0
const NUMBERS_LOST := 878.0
const BANNER := 120.0
const BANNER_SIZE := 0.76
const RECORDS := ["RETTUNGEN", "HANDLANGER", "SCHNELLSTER SIEG", "SIEGESSERIE"]
const RECORDS_X := [50.0, 188.0, 328.0, 530.0]
const FIGURE_HEADS := "res://data/figure_heads.json"
## Top of the heads on the canvas.
const HEAD_TOP := 272.0
## As PAD in the shader: room around the picture.
const FIGURE_PAD := 64.0
## How far the flames reach before they strike the villain's picture, and once it is gone.
const REACH_BEFORE := 0.86
const REACH_AFTER := 1.22

var level_label: Label
var xp_bar: SlantBar
var rank_name: Label
var _won := false
var _x := 0.0
var _canvas: Control
var _banner := Art.new()
var _age := 0.0
var _struck := false
var _reach := 1.0
var _reach_goal := 1.0
var _backdrop: ShaderMaterial
var _plates: Array[ShaderMaterial] = []
## {"node", "paint", "at", "dim", "cold"} for each hero.
var _figures: Array[Dictionary] = []
var _gaze := Vector2.ZERO
static var _heads := {}
## Colours of the winner: text, captions, soft text, weak text.
var _paper: Color
var _accent: Color
var _soft: Color
var _weak: Color
var _sound: Callable


func _init(victory: bool, sound: Callable) -> void:
	_won = victory
	_sound = sound
	_x = 0.0 if _won else NUMBERS_LOST
	_paper = Color("#f4fbff") if _won else Color("#fff1e8")
	_accent = Color("#6fd6f7") if _won else Color("#ff9c7d")
	_soft = Color("#a9ecff") if _won else Color("#ffc9b4")
	_weak = Color("#7fa9c9") if _won else Color("#c98d80")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	var backdrop := ColorRect.new()
	_backdrop = _painted(BACKDROP, {"villain": not _won})
	backdrop.material = _backdrop
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_banner)
	_canvas = Layout.make_canvas(self)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_age += minf(delta, 1.0 / 30.0)
	_reach = lerpf(_reach, _reach_goal, 1.0 - exp(-delta * 16.0))
	_banner.pose_result(size, _age, BANNER_SIZE, BANNER, _reach)
	_live(delta)
	if not _struck and _age >= Art.Impulse.HIT:
		_struck = true
		Parts.quake(_canvas, 9.0 * Art.Strike.studio_profile.wackeln_staerke)


## Everything that goes on for as long as the screen is shown.
func _live(delta: float) -> void:
	var heat := Art.Impulse.heat(_age)
	_backdrop.set_shader_parameter("age", _age)
	_backdrop.set_shader_parameter("heat", heat)
	_backdrop.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))
	for plate in _plates:
		plate.set_shader_parameter("age", _age)
	var pointer := (_canvas.get_local_mouse_position() / _canvas.size - Vector2(0.5, 0.5)).clamp(Vector2(-0.5, -0.5), Vector2(0.5, 0.5))
	_gaze = _gaze.lerp(pointer, 1.0 - exp(-delta * 5.0))
	for i in _figures.size():
		var figure := _figures[i]
		var node: TextureRect = figure.node
		var breath := sin(_age * (2.3 if _won else 1.7) + i * 1.9)
		var dim: Vector2 = figure.dim * (1.0 + 0.006 * breath)
		# Its feet stay, the chest rises; the bay in front of it moves a little less than the eye.
		var at: Vector2 = figure.at + Vector2((figure.dim.x - dim.x) * 0.5, figure.dim.y - dim.y)
		at += Vector2(sin(_age * 0.9 + i * 2.4) * 3.0, breath * -2.0) - _gaze * Vector2(10, 7)
		if _won:
			# A cheer runs through the team now and then.
			var turn := fposmod(_age * 0.24 - i * 0.045, 1.0) * 7.0
			if turn < 1.0 and _age > 2.0:
				at.y -= sin(turn * PI) * 13.0
		if figure.cold:
			at = figure.at
			dim = figure.dim
		node.position = at - Vector2.ONE * FIGURE_PAD
		node.size = dim + Vector2.ONE * FIGURE_PAD * 2.0
		var paint: ShaderMaterial = figure.paint
		paint.set_shader_parameter("at", at)
		paint.set_shader_parameter("dim", dim)
		paint.set_shader_parameter("heat", heat)


func canvas() -> Control:
	return _canvas


## Result and reason; a beaten villain's picture waits for the flames.
func headline(id: String, title: String, role: String, reason: String, villain: String) -> void:
	_banner.prepare_result(id, title, role, not _won)
	var line := _text(reason.trim_suffix(".").to_upper(), Vector2(334, 220) if _won else Vector2(74, 194), 26 if _won else 30, _soft, 2, 860.0 if _won else 780.0)
	line.name = "Reason"
	# Kept as written, only shown in capitals.
	line.uppercase = true
	line.text = reason.trim_suffix(".")
	if _won:
		var ring := ShatteredRing.new(villain)
		add_child(ring)
		# On a wide screen the flames are as much longer as the canvas is further away.
		ring.z_index = 20
		var place := func() -> void:
			ring.scale = _canvas.scale
			ring.position = _canvas.position + Vector2(1326, 4) * _canvas.scale
		place.call()
		_canvas.item_rect_changed.connect(place)
		ring.tree_exiting.connect(func() -> void: _canvas.item_rect_changed.disconnect(place))
		_reach = REACH_BEFORE
		_reach_goal = REACH_BEFORE
		ring.struck.connect(func() -> void:
			_reach = 1.06
			_reach_goal = 1.0
			_sound.call("hit", 0.0)
			Parts.quake(_canvas, 8.0 * Art.Strike.studio_profile.wackeln_staerke))
		ring.burst.connect(func() -> void:
			_reach_goal = REACH_AFTER
			_sound.call("glass_break", 0.0, -3.0))


## `stats`: {"hero", "damage", "ko"} for each hero.
func team(stats: Array) -> void:
	var n := stats.size()
	var bay_width := minf(330.0, (TEAM.size.x - (n - 1) * GAP) / n)
	var left := TEAM.position.x + (TEAM_WON if _won else 0.0) + (TEAM.size.x - n * bay_width - (n - 1) * GAP) * 0.5
	for i in n:
		var x := left + i * (bay_width + GAP)
		_plate(Rect2(x, TEAM.position.y, bay_width + TEAM.size.y * SLANT, TEAM.size.y), 0.75, 0.13 + i * 0.31)
	for i in n:
		var hero: HeroState = stats[i].hero
		var x := left + i * (bay_width + GAP)
		var figure := _figure(hero, Rect2(x, TEAM.position.y, bay_width, TEAM.size.y))
		_slam(figure, 0.05 + i * 0.09)
		_text(hero.name.to_upper(), Vector2(x + 12, 686), 32, _paper, 0, bay_width - 8)
		_icon("attack", Rect2(x + 12, 734, 26, 26), Color.WHITE, "Schaden")
		_text(str(int(stats[i].damage)), Vector2(x + 44, 728), 28, _soft)
		_icon("skull", Rect2(x + 90, 734, 26, 26), _soft, "K.O.")
		_text(str(int(stats[i].ko)), Vector2(x + 122, 728), 28, _soft)


## The head sits in the middle of the bay and fills it, whichever way the hero leans.
func _figure(hero: HeroState, bay: Rect2) -> Control:
	var texture := TableStyle.portrait(hero.id)
	var head: Array = heads().get(hero.id, [0.2, 0.8, 0.0])
	var shape := texture.get_height() / float(texture.get_width())
	var width := clampf(bay.size.x * 0.90 / maxf(0.1, head[1] - head[0]), bay.size.x * 1.12, bay.size.x * 1.46)
	# The feet stay below the edge of the bay, the head stands out above it.
	width = maxf(width, (bay.end.y + 6.0 - HEAD_TOP) / (shape * (1.0 - float(head[2]))))
	var dim := Vector2(width, width * shape)
	var at := Vector2(0, HEAD_TOP - float(head[2]) * dim.y)
	var neck := HEAD_TOP + 0.24 * dim.y
	var lean := (bay.end.y - neck) * SLANT
	at.x = bay.get_center().x + lean - (float(head[0]) + float(head[1])) * 0.5 * width
	# Not so far that the bay shows where the picture ends (some room for the breathing).
	at.x = clampf(at.x, bay.end.x + lean - width + 8.0, bay.position.x + lean - 8.0)
	var figure := HudSkin.picture(_canvas, texture, Rect2(at, dim).grow(FIGURE_PAD))
	figure.name = "Hero_" + hero.id
	var paint := _painted(HERO, {"villain": not _won, "mask": EndImpact.mask_of(hero.id), "at": at, "dim": dim, "neck": neck,
		"bay": Vector4(bay.position.x, bay.position.y, bay.size.x, bay.size.y), "out_cold": 1.0 if hero.ko else 0.0})
	figure.material = paint
	figure.pivot_offset = figure.size * 0.5
	_figures.append({"node": figure, "paint": paint, "at": at, "dim": dim, "cold": hero.ko})
	return figure


## Left and right side and top of the heads in the portraits (tools/make_figure_masks.py).
static func heads() -> Dictionary:
	if _heads.is_empty():
		_heads = JSON.parse_string(FileAccess.get_file_as_string(FIGURE_HEADS))
	return _heads


## [icon, caption, value, text of a value], three in a row.
func numbers(cells: Array) -> void:
	for i in cells.size():
		var row := floori(i / 3.0)
		if i % 3 == 0:
			_plate(Rect2(70 + _x - row * 23, 268 + row * 112, 632, 102), 0.18, 0.4 + row * 0.2)
		var x := 114.0 + _x - row * 23 + (i % 3) * 194
		var y := 268.0 + row * 112
		_icon(cells[i][0], Rect2(x, y + 28, 46, 46), Color.WHITE)
		_text(str(cells[i][1]).to_upper(), Vector2(x + 58, y + 12), 17, _accent, 2)
		_count(_text("0", Vector2(x + 56, y + 27), 50, _paper), float(cells[i][2]), cells[i][3], 0.15 + i * 0.06)


## Level, XP and records. EndScreen fills the bar; `xp` below 0 stands for a match that does not count.
func career(rank: Dictionary, xp: int, records: Array) -> void:
	_plate(Rect2(6 + _x, 494, 670, 190), 0.10, 0.77)
	level_label = _text("STUFE %d" % rank.level, Vector2(64 + _x, 500), 46, _paper)
	level_label.pivot_offset = level_label.size * 0.5
	rank_name = _text(str(rank.name).to_upper(), Vector2(252 + _x, 518), 28, _soft)
	if xp >= 0:
		var gain := _text("", Vector2(440 + _x, 502), 42, GOLD)
		gain.size.x = 200
		gain.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_count(gain, xp, func(v: float) -> String: return "+%d XP" % roundi(v), 0.35)
	xp_bar = SlantBar.new()
	xp_bar.color = Color("#22c6f5") if _won else Color("#ff7a4d")
	xp_bar.back = Color("#061a38") if _won else Color("#2a0610")
	Layout.place(_canvas, xp_bar, Rect2(56 + _x, 560, 574, 20))
	for i in records.size():
		var record: Dictionary = records[i]
		var broken: bool = record.broken and xp >= 0
		var x: float = RECORDS_X[i] + _x
		_text(RECORDS[i], Vector2(x, 592), 16, _accent, 1)
		var value := _text(str(record.text), Vector2(x, 608), 38, GOLD if broken else _paper)
		var note := _text("NEUER REKORD" if broken else "BEST " + str(record.best_text), Vector2(x, 652), 15, GOLD if broken else _weak, 1)
		if broken:
			for label: Label in [value, note]:
				_slam(label, 1.1 + i * 0.22)
			_later(1.1 + i * 0.22, _sound.bind("hit", 0.0, -6.0))


## Up to three lines below the numbers: [icon, text, colour]; "" shows no icon.
func news(lines: Array) -> void:
	for i in mini(3, lines.size()):
		var y := 696.0 + i * 32
		var x := 50.0 + _x - i * 6
		if not str(lines[i][0]).is_empty():
			Kit.appear(_icon(lines[i][0], Rect2(x, y + 3, 26, 26), lines[i][2]), 0.7 + i * 0.12, 8)
			x += 36
		Kit.appear(_text(str(lines[i][1]).to_upper(), Vector2(x, y), 24, lines[i][2], 1, 580.0), 0.7 + i * 0.12, 8)


## A longer sentence at the same place.
func note(text: String) -> void:
	Kit.appear(Kit.body(_canvas, text, Rect2(50 + _x, 696, 600, 90), 17, _paper), 0.7, 8)


func button(text: String, rect: Rect2, primary := false) -> Button:
	var result := Button.new()
	result.text = text
	Layout.place(_canvas, result, rect)
	if primary:
		HudSkin.button(result, "btn_primary", 32)
	else:
		var plate := _plate(Rect2(Vector2.ZERO, rect.size), 0.35, 0.3, result)
		plate.show_behind_parent = true
		var empty := StyleBoxEmpty.new()
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			result.add_theme_stylebox_override(state, empty)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			result.add_theme_color_override(state, _paper)
		result.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var shine := func() -> void:
			var lit := 0.15 if result.button_pressed else 1.1 if result.is_hovered() else 0.35
			(plate.material as ShaderMaterial).set_shader_parameter("lit", lit)
		for change: Signal in [result.mouse_entered, result.mouse_exited, result.button_down, result.button_up]:
			change.connect(shine, CONNECT_DEFERRED)
		result.add_theme_font_size_override("font_size", 25)
	result.add_theme_font_override("font", Art._type(0))
	var focus := TableStyle.panel(Color.TRANSPARENT, 0, 4)
	focus.border_color = TableStyle.GOLD
	focus.border_width_bottom = 3
	result.add_theme_stylebox_override("focus", focus)
	return result


# ---------------------------------------------------------------- pieces

func _plate(rect: Rect2, lit: float, seed_: float, parent: Control = null) -> ColorRect:
	var plate := ColorRect.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.material = _painted(PLATE, {"paint": load("res://assets/gui/hud/turn_flames.webp"), "villain": not _won,
		"dim": rect.size, "slant": SLANT, "lit": lit, "seed": seed_})
	_plates.append(plate.material as ShaderMaterial)
	Layout.place(parent if parent != null else _canvas, plate, rect)
	return plate


static func _painted(shader: Shader, values: Dictionary) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = shader
	for key: String in values:
		result.set_shader_parameter(key, values[key])
	return result


## Lettering of the banner; longer than `room` it gets smaller.
func _text(text: String, at: Vector2, fs: int, color: Color, tracking := 0, room := 0.0) -> Label:
	var font := Art._type(tracking)
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", fs if room <= 0.0 else TableStyle.fit(text, font, fs, room))
	label.add_theme_color_override("font_color", color)
	_canvas.add_child(label)
	label.reset_size()
	label.position = at
	return label


func _icon(kind: String, rect: Rect2, tint: Color, hint := "") -> Control:
	var icon := Kit.icon(_canvas, kind, rect, tint)
	if not hint.is_empty():
		icon.tooltip_text = hint
		icon.mouse_filter = Control.MOUSE_FILTER_PASS
	return icon


func _count(label: Label, value: float, fmt: Callable, delay: float) -> void:
	label.text = fmt.call(0.0)
	var tween := label.create_tween()
	tween.tween_interval(delay)
	tween.tween_method(func(v: float) -> void: label.text = fmt.call(v), 0.0, value, 0.7).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)


## Hammered on from close to the eye.
func _slam(node: Control, delay: float) -> void:
	node.pivot_offset = node.size * 0.5
	node.modulate.a = 0.0
	node.scale = Vector2.ONE * 1.28
	var tween := node.create_tween()
	tween.tween_interval(delay)
	tween.tween_property(node, "modulate:a", 1.0, 0.0)
	tween.tween_property(node, "scale", Vector2.ONE * 0.97, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(node, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _later(delay: float, action: Callable) -> void:
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(action)


## XP bar in the slant of the plates; what this match has added is gold.
class SlantBar extends Kit.FillBar:
	var back := Color.BLACK
	## Ratio before the match; 0 after a new level.
	var kept := 0.0

	func _draw() -> void:
		_strip(1.0, back)
		_strip(ratio, ComicEnd.GOLD)
		_strip(minf(kept, ratio), color)

	func _strip(part: float, tint: Color) -> void:
		var end := size.x * part
		if end >= 1.0:
			var lean := size.y * ComicEnd.SLANT
			draw_colored_polygon(PackedVector2Array([Vector2(lean, 0), Vector2(end + lean, 0), Vector2(end, size.y), Vector2(0, size.y)]), tint)
