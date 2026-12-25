class_name BarGlass
extends Control
## WIP "Leiste und Knöpfe aus Glas" (WipSettings.GLASS_HUD): the look of the StorylineBar. The
## bar keeps its nodes, their signals and the logic of the history; this puts them at new places
## on a rail of glass, lets the cards run out softly at both ends and glides when it is paged.
## Everything is noted before the first change, so undress() gives back the old rail exactly.

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
## The design of the glass is in 1600 × 900 units, the rail in 1920.
const K := 1.2
const FIRST_X := 216.0
## From the right edge of the rail to the villain's plate, in units of the rail.
const RIGHT := 593.0
const PLATE := Vector2(250, 80)
## Middle of the face on the plate and the room for it.
const FACE := Vector2(55, 40)
const FACE_ROOM := Vector2(80, 73)
## Cards beside the page on show that can glide into sight.
const BESIDE := 2
const OPEN_AFTER := 0.28

var window := Control.new()
var beside := Control.new()
var about := VillainGlass.new()
## How far the cards still have to glide to their places.
var glide := 0.0
var _speed := 0.0
var _bar: StorylineBar
var _pane := GlassPane.new(Rect2(), {"corner": 18.0, "reach": 70.0})
var _design := Control.new()
var _face := ColorRect.new()
var _ends := Vector2(-1, -1)
var _noted := {}
var _actor := ""
var _over := false
var _wait := 0.0
var _splits: Array[Control] = []


func _init(bar: StorylineBar) -> void:
	_bar = bar
	name = "Glass"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_design.scale = Vector2.ONE * K
	_design.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_design)
	_design.add_child(_pane)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.material = Kit.paint(preload("res://scripts/view/glass/glass_face.gdshader"), {"dim": PLATE})
	_face.size = PLATE + Vector2.ONE * 60.0
	_design.add_child(_face)
	for i in 2:
		var line := Line2D.new()
		line.antialiased = true
		line.width = 1.4
		line.default_color = Color(0.55, 0.80, 1.0, 0.28)
		line.points = PackedVector2Array([Vector2(8, 14), Vector2(-8, 67)])
		_design.add_child(line)
	window.name = "Window"
	window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	window.draw.connect(_draw_window)
	beside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.add_child(beside)
	_design.add_child(about)


## The rail takes on the glass.
func dress() -> void:
	_bar.add_child(self)
	_bar.move_child(self, 0)
	_bar.add_child(window)
	_bar.move_child(window, 1)
	for node: Control in _bar.classic_parts + [_bar.portrait, _bar.cards, _bar._prev, _bar._next, _bar.countdown, _bar.settings, _bar.log_button,
			_bar._title, _bar._number, _bar._actor_title, _bar._life, _bar._deck, _bar.plot, _bar._plan_title, _bar._life_icon, _bar._plan_icon]:
		_note(node)
	for node: Control in _bar.classic_parts:
		node.hide()
	_bar.cards.reparent(window, false)
	_label(_bar._title, Vector2(29, 9), 26, Kit.PAPER)
	_label(_bar._number, Vector2(30, 39), 16, Kit.SOFT, 1)
	_put(_bar.countdown, Rect2(31, 61, 104, 15), 1.0)
	_label(_bar._actor_title, Vector2(103, 9), 21, Color("#ffb3a4"))
	_put(_bar._life_icon, Rect2(101, 36, 27, 25))
	_split(_bar._life, Rect2(133, 32, 74, 34), 29, 17, Color("#d8c4cc"))
	_label(_bar.plot, Vector2(103, 61), 16, Color("#ffd05a"))
	_label(_bar._plan_title, Vector2(222, 15), 17, Color("#a9d8fc"))
	_put(_bar._plan_icon, Rect2(221, 40, 29, 31))
	_split(_bar._deck, Rect2(256, 41, 62, 34), 29, 17, Color("#a9c4dc"))
	for entry: Array in [[_bar.log_button, Rect2(323, 26, 104, 38), 15, "page", 17], [_bar.settings, Rect2(434, 26, 38, 38), 15, "gear", 21]]:
		var button: Button = entry[0]
		_put(button, entry[1])
		GlassKey.dress(button, roundi(entry[2] * K))
		button.icon = load("res://assets/gui/glass/%s.png" % entry[3])
		button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT if not button.text.is_empty() else HORIZONTAL_ALIGNMENT_CENTER
		button.expand_icon = false
		button.add_theme_constant_override("icon_max_width", roundi(entry[4] * K))
		button.add_theme_constant_override("h_separation", 7)
		button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for entry: Array in [[_bar._prev, -1.0], [_bar._next, 1.0]]:
		var button: TextureButton = entry[0]
		for key in ["texture_normal", "texture_hover", "texture_pressed", "texture_disabled"]:
			button.set(key, null)
		button.size = Vector2(38, 76)
		SoftArrow.new(button, entry[1])
	# The whole plate answers to the pointer; its own picture is the one on the glass.
	_bar.portrait.self_modulate.a = 0.0
	_put(_bar.portrait, Rect2(0, 5, 212, 80))
	_bar.portrait.scale = Vector2.ONE
	_bar.portrait.mouse_entered.connect(_point.bind(true))
	_bar.portrait.mouse_exited.connect(_point.bind(false))
	refresh()


func undress() -> void:
	_bar.cards.reparent(_bar, false)
	_bar.portrait.mouse_entered.disconnect(_point)
	_bar.portrait.mouse_exited.disconnect(_point)
	for button: Control in [_bar._prev, _bar._next]:
		for child in button.get_children():
			child.queue_free()
	for fraction in _splits:
		fraction.queue_free()
	for node: Control in _noted:
		var old: Dictionary = _noted[node]
		for key: String in old:
			if not key.begins_with("theme:"):
				node.set(key, old[key])
		if node is Label:
			node.add_theme_font_override("font", old["theme:font"])
			node.add_theme_font_size_override("font_size", old["theme:size"])
			node.add_theme_color_override("font_color", old["theme:color"])
	for button: Button in [_bar.log_button, _bar.settings]:
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			button.remove_theme_stylebox_override(state)
		for name in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
			button.remove_theme_color_override(name)
	_bar.skin_buttons()
	window.queue_free()
	queue_free()


func _note(node: Control) -> void:
	var old := {}
	for key in ["position", "size", "scale", "visible", "self_modulate", "clip_contents"]:
		old[key] = node.get(key)
	if node is Label:
		old.merge({"horizontal_alignment": node.horizontal_alignment, "clip_text": node.clip_text, "theme:font": node.get_theme_font("font"),
			"theme:size": node.get_theme_font_size("font_size"), "theme:color": node.get_theme_color("font_color")})
	elif node is TextureButton:
		for key in ["texture_normal", "texture_hover", "texture_pressed", "texture_disabled"]:
			old[key] = node.get(key)
	elif node is Button:
		old.icon = node.icon
	_noted[node] = old


func _put(node: Control, rect: Rect2, zoom := K) -> void:
	node.position = rect.position * K
	node.size = rect.size * zoom


func _label(label: Label, at: Vector2, fs: int, color: Color, tracking := 0) -> void:
	var font := Kit.Art._type(tracking)
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", roundi(fs * K))
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.clip_text = false
	label.position = at * K
	label.size = Vector2(110, font.get_height(fs)) * K


func _split(label: Label, rect: Rect2, large: int, small: int, rest: Color) -> void:
	_put(label, rect)
	label.self_modulate.a = 0.0
	_splits.append(Fraction.new(label, roundi(large * K), roundi(small * K), Kit.PAPER, rest))


## The numbers and names of the rail have changed.
func refresh() -> void:
	var name := _bar._actor_title.text.get_slice(" (", 0)
	_bar._actor_title.text = name
	_bar._actor_title.add_theme_font_size_override("font_size", TableStyle.fit(name, Kit.Art._type(0), roundi(21 * K), 106.0 * K))
	_bar._number.text = _bar._number.text.trim_prefix("0")
	var fs := TableStyle.fit(_bar.plot.text, Kit.Art._type(0), roundi(16 * K), 106.0 * K)
	_bar.plot.add_theme_font_size_override("font_size", fs)
	_bar.portrait.tooltip_text = ""
	if _actor != _bar.portrait.actor_id:
		_actor = _bar.portrait.actor_id
		var art := texture()
		_face.visible = art != null
		if art != null:
			var place := VillainFaces.place(_actor, art, FACE, FACE_ROOM)
			for key: String in ["art", "place", "face_end"]:
				(_face.material as ShaderMaterial).set_shader_parameter(key, {"art": art, "place": Vector4(place.position.x, place.position.y, place.size.x, place.size.y),
					"face_end": place.position.x + place.size.x * float(VillainFaces.box(_actor)[1])}[key])
	if about.visible:
		_present()


## The large portrait of whoever is on the plate.
func texture() -> Texture2D:
	if _actor.begins_with("res://"):
		return load(_actor)
	var path := TableStyle.selection_portrait_path(_actor, false)
	return load(path) if not path.is_empty() and not path.ends_with(".tres") else TableStyle.portrait(_actor)


func layout(reserved: float) -> void:
	var wide := _bar.size.x / K
	_pane.lay(Rect2(12, 4, wide - 24.0, 82))
	var left := wide - RIGHT / K
	_face.position = Vector2(left - 30.0, 5.0 - 30.0)
	_design.get_child(2).position = Vector2(left + 211.0, 5)
	_design.get_child(3).position = Vector2(left + 309.0, 5)
	about.position = Vector2(wide - 12.0 - VillainGlass.WIDTH, 95)
	window.position = Vector2(0, -20)
	window.size = Vector2(_bar.size.x, 150)
	_bar._prev.position = Vector2(155 * K - 19.0, 15)
	_bar._next.position = Vector2(_bar.size.x - RIGHT - reserved - 38.0, 15)
	_slide()
	window.queue_redraw()


## Cards run out below the arrows, but only where some are hidden.
func _draw_window() -> void:
	var from := Vector2(148.0, 172.0) * K
	var to := Vector2(_bar._next.position.x + 2.0, _bar._next.position.x + 38.0)
	var mid := (from.y + to.x) * 0.5
	var left := Color(1, 1, 1, 1.0 - _ends.x)
	var right := Color(1, 1, 1, 1.0 - _ends.y)
	var h := window.size.y
	for part: Array in [[from.x, from.y, left, Color.WHITE], [from.y, mid, Color.WHITE, Color.WHITE], [mid, to.x, Color.WHITE, Color.WHITE], [to.x, to.y, Color.WHITE, right]]:
		window.draw_polygon(PackedVector2Array([Vector2(part[0], 0), Vector2(part[1], 0), Vector2(part[1], h), Vector2(part[0], h)]),
			PackedColorArray([part[2], part[3], part[3], part[2]]))


## The page has changed: the cards beside it, which show below the arrows and while it glides.
func rebuild() -> void:
	for child in beside.get_children():
		beside.remove_child(child)
		child.queue_free()
	var first := _bar._first
	var total := _bar._shown.size()
	for i: int in range(maxi(0, first - BESIDE), first) + range(first + _bar._slots, mini(total, first + _bar._slots + BESIDE)):
		var strip := StoryStrip.new()
		strip.setup(_bar._game.storyline[i], _bar._game.villain, i + 1, i == total - 1)
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strip.position.x = (i - first) * StorylineBar.STEP
		beside.add_child(strip)


## The page moved on by `cards`: they glide there from where they are.
func turn_page(cards: int) -> void:
	glide = clampf(glide + cards * StorylineBar.STEP, -BESIDE * StorylineBar.STEP, BESIDE * StorylineBar.STEP)
	_slide()


func _slide() -> void:
	_bar.cards.position = Vector2(FIRST_X + glide, 33)
	beside.position = _bar.cards.position


func _point(on: bool) -> void:
	_over = on
	_wait = OPEN_AFTER
	if not on:
		about.open(false)


func _present() -> void:
	about.present(_bar._game, texture(), _actor, _bar._actor_title.text)


func _process(delta: float) -> void:
	if _over and _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0 and _bar.portrait.is_visible_in_tree():
			_present()
			about.open(true)
	if glide != 0.0:
		var left := minf(delta, 0.1)
		while left > 0.0:
			var t := minf(left, 1.0 / 240.0)
			_speed += (-glide * 121.0 - _speed * 22.0) * t
			glide += _speed * t
			left -= t
		if absf(glide) < 0.3 and absf(_speed) < 4.0:
			glide = 0.0
			_speed = 0.0
		_slide()
	var goal := Vector2(0.0 if _bar._first == 0 else 1.0, 0.0 if _bar._first + _bar._slots >= _bar._shown.size() else 1.0)
	if _ends != goal:
		_ends = goal if _ends.x < 0.0 else _ends.move_toward(goal, delta * 6.0)
		window.queue_redraw()
