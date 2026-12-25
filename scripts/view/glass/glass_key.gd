class_name GlassKey
extends StyleBox
## WIP: the quiet glass button of the match (Protokoll, gear, BOT, the handles of the decks):
## two cut corners, a thin line, no light at rest.

const LINE := Color(0.55, 0.85, 1.0, 0.55)
const FILL := Color(0.10, 0.20, 0.31, 0.88)
var line := LINE
var fill := FILL
var cut := 9.0


static func make(p_line: Color, p_fill: Color, p_cut := 9.0) -> GlassKey:
	var box := GlassKey.new()
	box.line = p_line
	box.fill = p_fill
	box.cut = p_cut
	return box


## The four looks of a button; its text and icon are the button's own.
static func dress(button: Button, fs: int, p_cut := 9.0) -> void:
	var looks := {
		"normal": make(LINE, FILL, p_cut), "hover": make(Color(0.75, 0.95, 1.0, 0.95), Color(0.15, 0.32, 0.47, 0.94), p_cut),
		"pressed": make(Color(TableStyle.GOLD, 0.9), Color(0.07, 0.14, 0.22, 0.95), p_cut), "disabled": make(Color(LINE, 0.22), Color(FILL, 0.5), p_cut)}
	looks.hover_pressed = looks.pressed
	for state: String in looks:
		looks[state].set_content_margin_all(0)
		if button.icon != null or not button.text.is_empty():
			looks[state].content_margin_left = 10 if not button.text.is_empty() else 0
		button.add_theme_stylebox_override(state, looks[state])
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_font_override("font", preload("res://scripts/view/turn/turn_art.gd")._type(0))
	button.add_theme_font_size_override("font_size", fs)
	for name in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(name, GlassKit.PAPER)
	button.add_theme_color_override("font_disabled_color", Color(GlassKit.SOFT, 0.5))
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func outline(rect: Rect2, corner: float) -> PackedVector2Array:
	var a := rect.position
	var b := rect.end
	return PackedVector2Array([a + Vector2(corner, 0), Vector2(b.x, a.y), b - Vector2(0, corner), b - Vector2(corner, 0), Vector2(a.x, b.y), a + Vector2(0, corner)])


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var points := outline(rect.grow(-0.7), cut)
	RenderingServer.canvas_item_add_polygon(to_canvas_item, points, PackedColorArray([fill]))
	points.append(points[0])
	RenderingServer.canvas_item_add_polyline(to_canvas_item, points, PackedColorArray([line]), 1.5, true)
