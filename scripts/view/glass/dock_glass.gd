class_name DockGlass
extends RefCounted
## WIP "Leiste und Knöpfe aus Glas" (WipSettings.GLASS_HUD): the look of the ActionDock, in its
## units (1920). The dock keeps its buttons, icons and logic; here they get glass, the colour of
## their symbol and the dots.

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const ROW := preload("res://scripts/view/glass/glass_row.gdshader")
const AT := Vector2(14.4, 114)
const ROWS := Vector2(0, 78)
const SIZE := Vector2(247, 50)
const HEAD := Vector2(278, 67)
const PAD := 24.0
const TONES := {
	Sym.MOVE: Color("#5fd03a"), Sym.ATTACK: Color("#ff4a3d"), Sym.HEROIC: Color("#ffbf2e"), Sym.WILD: Color("#48c8ff"),
	"special": Color("#b06bff"), "threat": Color("#b06bff"), "equipment": Color("#b9c6d6")}
const DIM := Color("#7f95b0")


static func on() -> bool:
	return WipSettings.enabled(WipSettings.GLASS_HUD)


## The plate of the hero whose turn it is. Returns the line below the name.
static func head(parent: Control, hero: HeroState, title: String, state: String) -> Label:
	var pane := GlassPane.new(Rect2(Vector2.ZERO, HEAD), {"corner": 15.0, "reach": 40.0})
	parent.add_child(pane)
	var art := portrait(hero.id)
	if art != null:
		var ratio := float(art.get_height()) / art.get_width()
		var top := head_top(hero.id)
		# From the crown down past the chin.
		var high := HEAD.y / 0.50
		var wide := high / ratio
		pane.show_art(art, Rect2(-2.0, -maxf(0.0, top - 0.015) * high, wide, high))
		pane.tune({"fade_right": Vector2(wide * 0.66, wide * 0.99)})
	Kit.lettering(parent, title, Vector2(96, 8), 26, Kit.PAPER, 0, 172.0)
	return Kit.lettering(parent, state, Vector2(97, 35), 18, Kit.GOLD, 1, 172.0)


static func portrait(id: String) -> Texture2D:
	var path := TableStyle.selection_portrait_path(id, false)
	return load(path) if not path.is_empty() and not path.ends_with(".tres") else TableStyle.portrait(id)


static var _heads := {}


static func head_top(id: String) -> float:
	if _heads.is_empty():
		_heads = JSON.parse_string(FileAccess.get_file_as_string("res://data/figure_heads.json"))
	return float(_heads[id][2]) if _heads.has(id) else 0.03


## One action. `mark` is the picture at the end instead of the amount ("" for none), `note` the
## small line below the name. Returns {"icon", "count"}; "count" is null with a mark.
static func row(button: Button, sym: String, title: String, amount: int, mark: String, note: String) -> Dictionary:
	button.custom_minimum_size = SIZE
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.mouse_default_cursor_shape = Control.CURSOR_ARROW if button.disabled else Control.CURSOR_POINTING_HAND
	var free := mark.is_empty()
	var plate := ColorRect.new()
	plate.name = "Plate"
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.material = Kit.paint(ROW, {"dim": SIZE, "hot": TONES.get(sym, TONES.special), "on": 1.0 if free else 0.0})
	plate.position = -Vector2.ONE * PAD
	plate.size = SIZE + Vector2.ONE * PAD * 2.0
	button.add_child(plate)
	# Chosen, or a little of it below the pointer; the button draws itself when that changes.
	button.draw.connect(func() -> void:
		var pick := 1.0 if button.button_pressed else 0.32 if button.is_hovered() and not button.disabled else 0.0
		(plate.material as ShaderMaterial).set_shader_parameter("pick", pick))
	var icon := HudSkin.picture(button, HudSkin.art(sym + "_sticker"), Rect2(3, 0, 50, 50))
	icon.pivot_offset = icon.size * 0.5
	if not free:
		icon.modulate = Color(0.55, 0.62, 0.72, 0.62)
	Kit.lettering(button, title.to_upper(), Vector2(67, 11 if note.is_empty() else 3), 24, Kit.PAPER if free else DIM, 0, 124.0)
	if not note.is_empty():
		Kit.lettering(button, note, Vector2(68, 29), 14, Kit.GOLD if free else DIM, 1, 130.0)
	var count: Label = null
	if free:
		count = Kit.lettering(button, "×%d" % amount, Vector2(0, 7), 30)
		count.position.x = SIZE.x - 17.0 - count.size.x
	else:
		HudSkin.picture(button, HudSkin.art(mark), Rect2(SIZE.x - 41, 13, 24, 24)).modulate.a = 0.75
	return {"icon": icon, "count": count}


## The window with the targets, in the colour of what pays for them.
static func panel(pane: GlassPane, title: Label, size: Vector2, group: String) -> void:
	var tone: Color = TONES.get(group, TONES.special)
	pane.lay(Rect2(Vector2.ZERO, size))
	pane.tune({"light": tone, "corner": 15.0, "reach": 34.0, "solid": 0.94})
	title.add_theme_color_override("font_color", tone.lightened(0.25))


## One target. The text stays the button's own, but it is written in the lettering of the glass.
static func choice(button: Button, group: String) -> void:
	var tone: Color = TONES.get(group, TONES.special)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for name in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(name, Color.TRANSPARENT)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var strip := Kit.strip(button, Rect2(0, 1, 244, 41), [tone.darkened(0.70), tone])
	var text := Kit.lettering(button, button.text, Vector2(48, 9), 22, Kit.PAPER, 0, 162.0)
	text.uppercase = true
	text.add_theme_font_size_override("font_size", TableStyle.fit(button.text.to_upper(), Kit.Art._type(0), 22, 162.0))
	var sign := HudSkin.picture(button, preload("res://assets/gui/glass/forward.png"), Rect2(216, 14, 16, 16))
	var show := func() -> void:
		strip.visible = button.is_hovered() or button.button_pressed
		sign.modulate = tone if strip.visible else Color("#6d88a5")
	button.draw.connect(show)
	show.call()
