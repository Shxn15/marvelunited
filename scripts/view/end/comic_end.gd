class_name ComicEnd
extends Control
## WIP: the end of a match in the style of the turn banner. The winner's colour lies over the
## table, his banner carries the result; the heroes stand in slanted bays, the numbers of the
## match and the career beside them. After a victory the villain's ring lies broken.
##
## EndScreen creates it hidden, fills in the career and wires the buttons; play() starts it.

const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
const Parts := preload("res://scripts/view/end/end_parts.gd")
const Art := preload("res://scripts/view/turn/turn_art.gd")
const PLATE := preload("res://scripts/view/end/end_plate.gdshader")
const HERO := preload("res://scripts/view/end/end_hero.gdshader")
const BROKEN := preload("res://scripts/view/end/end_broken.gdshader")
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

var level_label: Label
var xp_bar: SlantBar
var rank_name: Label
var _won := false
var _x := 0.0
var _canvas: Control
var _banner := Art.new()
var _age := 0.0
var _struck := false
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
	backdrop.material = _painted(BACKDROP, {"villain": not _won})
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_banner)
	_canvas = Layout.make_canvas(self)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_age += minf(delta, 1.0 / 30.0)
	_banner.pose_result(size, _age, BANNER_SIZE, BANNER)
	if not _struck and _age >= Art.Impulse.HIT:
		_struck = true
		Parts.quake(_canvas, 9.0 * Art.Strike.studio_profile.wackeln_staerke)


func canvas() -> Control:
	return _canvas


## Result, reason and the broken ring.
func headline(id: String, title: String, role: String, reason: String, villain: String) -> void:
	_banner.prepare_result(id, title, role, not _won)
	var line := _text(reason.trim_suffix(".").to_upper(), Vector2(334, 220) if _won else Vector2(74, 194), 26 if _won else 30, _soft, 2, 860.0 if _won else 780.0)
	line.name = "Reason"
	# Kept as written, only shown in capitals.
	line.uppercase = true
	line.text = reason.trim_suffix(".")
	if _won:
		var ring := BrokenRing.new(villain)
		_canvas.add_child(ring)
		ring.position = Vector2(1290, -32)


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


func _figure(hero: HeroState, bay: Rect2) -> Control:
	var texture := TableStyle.portrait(hero.id)
	var width := maxf(bay.size.x * 1.26, 290.0)
	var dim := Vector2(width, width * texture.get_height() / texture.get_width())
	# The feet stay below the edge of the bay, the head stands out above it.
	var at := Vector2(bay.get_center().x + bay.size.y * SLANT * 0.62 - width * 0.5, minf(bay.position.y - 50.0, bay.end.y - dim.y + 46.0))
	at.y = maxf(at.y, 262.0)
	var figure := HudSkin.picture(_canvas, texture, Rect2(at, dim).grow(14.0))
	figure.name = "Hero_" + hero.id
	figure.material = _painted(HERO, {"villain": not _won, "mask": EndImpact.mask_of(hero.id), "at": at, "dim": dim,
		"bay": Vector4(bay.position.x, bay.position.y, bay.size.x, bay.size.y), "out_cold": 1.0 if hero.ko else 0.0})
	figure.pivot_offset = figure.size * 0.5
	return figure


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
			_icon(lines[i][0], Rect2(x, y + 3, 26, 26), lines[i][2])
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


func _icon(kind: String, rect: Rect2, tint: Color, hint := "") -> void:
	var icon := Kit.icon(_canvas, kind, rect, tint)
	if not hint.is_empty():
		icon.tooltip_text = hint
		icon.mouse_filter = Control.MOUSE_FILTER_PASS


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


## The villain's ring from the turn banner, struck in two by the end of the flames.
class BrokenRing extends Control:
	const SPLINTERS := [Color("#0a1a38"), Color("#8fa6c4"), Color("#5fe0ff")]
	const HIT := Vector2(36, 156)
	var _id := ""

	func _init(id: String) -> void:
		_id = id
		size = Vector2(312, 312)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		var picture := TableStyle.portrait(_id)
		var crop := Art.face_crop(_id, picture)
		HudSkin.picture(self, picture, Rect2(Vector2.ZERO, size)).material = ComicEnd._painted(BROKEN,
			{"pic": picture, "crop_at": Vector2(crop.x, crop.y), "crop": Vector2(crop.z, crop.w) * 0.905})
		var chips := Splinters.new()
		add_child(chips)

	func _draw() -> void:
		var star := PackedVector2Array()
		for i in 28:
			star.append(Vector2.from_angle(TAU * i / 28.0 + 0.1) * ([74.0, 24.0, 46.0, 21.0][i % 4] * (1.35 if i % 8 == 0 else 1.0)))
		draw_set_transform(HIT, 0.0, Vector2.ONE * 1.35)
		draw_colored_polygon(star, Color(0.1, 0.8, 1.0, 0.55))
		draw_set_transform(HIT)
		draw_colored_polygon(star, Color("#eafcff"))

	## Chips of the ring in front of it.
	class Splinters extends Control:
		func _ready() -> void:
			mouse_filter = Control.MOUSE_FILTER_IGNORE

		func _draw() -> void:
			var rng := RandomNumberGenerator.new()
			rng.seed = 11
			for i in 15:
				var z := rng.randf_range(5, 17)
				var at := HIT + Vector2(9, 0) + Vector2.from_angle(rng.randf_range(1.2, 5.0)) * rng.randf_range(30, 105)
				draw_set_transform(at, rng.randf() * TAU)
				draw_colored_polygon(PackedVector2Array([Vector2(-z, -z * 0.3), Vector2(z, -z * 0.55), Vector2(z * 0.2, z * 0.7)]), SPLINTERS[i % 3])
