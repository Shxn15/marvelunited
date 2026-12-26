class_name GalleryFrame
extends Control
## What stands over the wall of the gallery, on the 1600 x 900 canvas: the name of the one in the middle,
## the rail at the foot with the teams or with his pages, and the keys around them. It only shows and
## tells; what happens then is up to gallery_screen.gd.

signal kind_picked(villains: bool)
## 0: all of them, otherwise the number of the team or set.
signal team_picked(index: int)
signal searched(words: String)
signal filter_wanted
signal page_picked(index: int)
signal starred
signal stepped(side: int)
signal chosen
signal left

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
const LIFE := preload("res://assets/gui/hud/life.png")
const PLANS := preload("res://assets/gui/hud/masterplan.png")
const RAIL := Rect2(12, 836, 1576, 52)

var star: Button
var search: LineEdit
var filter_key: Button
var kinds := WordTabs.new(25, 26.0)
var teams := WordTabs.new(20, 30.0)
var pages := WordTabs.new(20, 28.0)
var arrows: Array[Button] = []
var _figure := Button.new()
var _name: Label
var _facts: Label
var _pane: GlassPane
var _all := Control.new()
var _one := Control.new()
var _signs: SymbolRows
var _record: Label
var _life := TextureRect.new()
## Everything but the way back.
var _rest := Control.new()
var _names: Control
var _aside: Tween


func _init() -> void:
	name = "Frame"
	size = Vector2(1600, 900)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Below everything else: whoever stands in the middle can be clicked.
	_figure.name = "Figure"
	_figure.focus_mode = Control.FOCUS_NONE
	_figure.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		_figure.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	add_child(_figure)
	_figure.pressed.connect(func() -> void: chosen.emit())
	_calm(self, Rect2(-48, -45, 192, 189), 0.95)
	Glyph.key(self, "back", Rect2(28, 28, 50, 46), "Zurück (Esc)").pressed.connect(func() -> void: left.emit())
	_rest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rest)
	_calm(_rest, Rect2(416, 711, 768, 153), 0.80)
	_name = Kit.lettering(_rest, "", Vector2.ZERO, 84)
	Kit.shade(_name)
	_facts = Kit.lettering(_rest, "", Vector2(0, 40), 19, Kit.SOFT, 2)
	Kit.shade(_facts)
	_pane = LobbyKit.pane(_rest, RAIL, LobbyKit.SKY, {"corner": 16.0, "reach": 70.0, "solid": 0.88})
	for part: Control in [_all, _one]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_rest.add_child(part)
	_build_all()
	_build_one()
	star = Glyph.key(_rest, "star", Rect2(1520, 842, 52, 40))
	star.pressed.connect(func() -> void: starred.emit())
	for side: int in [-1, 1]:
		var arrow := Glyph.key(_rest, "back" if side < 0 else "forward", Rect2(775 + side * 262, 767, 50, 46), "Zum vorigen" if side < 0 else "Zum nächsten")
		arrow.pressed.connect(func() -> void: stepped.emit(side))
		arrows.append(arrow)


## The rail while everybody hangs there.
func _build_all() -> void:
	kinds.position = Vector2(44, 840)
	_all.add_child(kinds)
	kinds.show_words(["HELDEN", "SCHURKEN"])
	kinds.picked.connect(func(index: int) -> void: kind_picked.emit(index == 1))
	var line := Line2D.new()
	line.antialiased = true
	line.width = 1.4
	line.default_color = Color(0.55, 0.80, 1.0, 0.28)
	var x := 44.0 + kinds.size.x + 28.0
	line.points = PackedVector2Array([Vector2(x + 3.6, 849), Vector2(x - 3.6, 875)])
	_all.add_child(line)
	teams.position = Vector2(x + 26.0, 842)
	_all.add_child(teams)
	teams.picked.connect(func(index: int) -> void: team_picked.emit(index))
	search = LobbyKit.field(_all, "NAME SUCHEN …", Rect2(1258, 842, 196, 40), 17)
	search.name = "Search"
	search.text_changed.connect(func(words: String) -> void: searched.emit(words))
	filter_key = Glyph.key(_all, "filter", Rect2(1462, 842, 52, 40), "Alle Seasons, Teams und Sets")
	filter_key.pressed.connect(func() -> void: filter_wanted.emit())


## The rail for one of them.
func _build_one() -> void:
	pages.position = Vector2(44, 842)
	_one.add_child(pages)
	pages.picked.connect(func(index: int) -> void: page_picked.emit(index))
	_record = Kit.lettering(_one, "", Vector2(0, 848), 20, Kit.SOFT, 1)
	_life.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_life.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_life.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_life.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_life.size = Vector2.ONE * 30.0
	_one.add_child(_life)


## A soft dark place behind letters.
func _calm(parent: Control, rect: Rect2, most: float) -> void:
	var fade := Gradient.new()
	fade.set_color(0, Color(0.006, 0.010, 0.030, most))
	fade.set_color(1, Color(0.006, 0.010, 0.030, 0.0))
	fade.add_point(0.45, Color(0.006, 0.010, 0.030, most * 0.62))
	var round_of := GradientTexture2D.new()
	round_of.gradient = fade
	round_of.fill = GradientTexture2D.FILL_RADIAL
	round_of.fill_from = Vector2(0.5, 0.5)
	round_of.fill_to = Vector2(1.0, 0.5)
	var soft := TextureRect.new()
	soft.texture = round_of
	soft.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	soft.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Layout.place(parent, soft, rect)


## The teams of the heroes, or the sets of the opponents, as many as fit.
func show_teams(villains: bool, words: Array) -> void:
	kinds.pick(int(villains), not is_visible_in_tree())
	teams.show_words(words, 0, search.position.x - 22.0 - teams.position.x)


## Who stands in the middle. `alone`: only he, with the rail that belongs to him.
func show_one(words: String, facts: String, alone: bool, villain: bool) -> void:
	_pane.tune({"light": LobbyKit.CORAL if villain else LobbyKit.SKY})
	var font := Kit.Art._type(0)
	var fs := TableStyle.fit(words, font, 84, 440.0 if alone else 700.0)
	_name.text = words
	_name.add_theme_font_size_override("font_size", fs)
	_name.reset_size()
	# Smaller letters stand on the same line.
	_name.position = Vector2(800.0 - _name.size.x * 0.5, 738.0 + (font.get_ascent(84) - font.get_ascent(fs)) * 0.86)
	_facts.text = facts
	_facts.reset_size()
	_facts.position.x = 800.0 - _facts.size.x * 0.5
	_all.visible = not alone
	_one.visible = alone
	_figure.visible = not alone
	star.tooltip_text = "Favorit (F)" if alone else "Nur Favoriten"


## His pages, what is in his deck, and how often he played or what he has to lose.
func show_actor(actor: Dictionary, villain: bool, words: Array, team: int, rows: Array) -> void:
	pages.show_words(words)
	var right := star.position.x - 24.0
	if villain:
		_record.text = GalleryBook.lives(actor)
		_life.texture = PLANS if GalleryBook.by_plans(actor) else LIFE
	else:
		var played := MatchStats.for_hero(rows, str(actor.id))
		var won := played.filter(func(row: Dictionary) -> bool: return row.won).size()
		_record.text = "NOCH NIE GESPIELT" if played.is_empty() else "%d %s   ·   %d %s" % [played.size(), "PARTIE" if played.size() == 1 else "PARTIEN", won, "SIEG" if won == 1 else "SIEGE"]
	_life.visible = villain and not _record.text.is_empty()
	_record.add_theme_color_override("font_color", Kit.PAPER if villain else Kit.SOFT)
	_record.reset_size()
	_record.position = Vector2(right - _record.size.x, 862.0 - _record.size.y * 0.5)
	_life.position = Vector2(_record.position.x - 38.0, 847.0)
	var left_end := pages.position.x + pages.size.x
	var end := right if _record.text.is_empty() else _life.position.x if villain else _record.position.x
	if _signs != null:
		_signs.queue_free()
	_signs = SymbolRows.line(34.0, end - left_end - 56.0)
	_one.add_child(_signs)
	_signs.show_values(SymbolRows.of_foe(actor, team) if villain else SymbolRows.of_hero(actor), villain, true)
	_signs.position = Vector2((left_end + end - _signs.size.x) * 0.5, 845.0)


## The names of the cards at these places of the wall (WallLayout), each below its card; none without words.
func name_cards(words := [], hung := {}) -> void:
	if _names != null:
		_names.queue_free()
		_names = null
	if words.is_empty():
		return
	_names = Control.new()
	_names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rest.add_child(_names)
	var half: float = (hung.dim.x + 10.0) * 0.5 * PictureWall.unit() / PictureWall.ROUND
	for i in words.size():
		var foot: Vector2 = hung.places[i] + Vector2(0, hung.dim.y * 0.5)
		var left := PictureWall.seen(foot - Vector2(half, 0))
		var right := PictureWall.seen(foot + Vector2(half, 0))
		var label := Kit.lettering(_names, str(words[i]).to_upper(), Vector2.ZERO, 19)
		Kit.shade(label)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_constant_override("line_spacing", -4)
		label.position = Vector2(left.x, maxf(left.y, right.y) + 5.0)
		label.size = Vector2(right.x - left.x, 0.0)
	_names.modulate.a = 0.0
	_names.create_tween().tween_property(_names, "modulate:a", 1.0, 0.3).set_delay(0.15)


## While a picture is in front only the way back stays.
func step_aside(on: bool) -> void:
	if _aside != null:
		_aside.kill()
	_rest.show()
	_aside = create_tween()
	_aside.tween_property(_rest, "modulate:a", 0.0 if on else 1.0, 0.18)
	if on:
		_aside.tween_callback(_rest.hide)


## Where the one in the middle is seen, in parts of the picture (StageFigure.frame()).
func place_figure(frame: Rect2) -> void:
	_figure.position = (frame.position + Vector2(frame.size.x * 0.15, 0.0)) * Vector2(1600, 900)
	_figure.size = Vector2(frame.size.x * 0.7, frame.size.y) * Vector2(1600, 900)
