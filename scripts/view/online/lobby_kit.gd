class_name LobbyKit
extends RefCounted
## Parts of the online lobby in the glass of the match, in the units of a 1600 x 900 picture.

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const SKY := GlassPane.SKY
const GREEN := EndGlass.GREEN
const CORAL := EndGlass.CORAL
const GOLD := Kit.GOLD
const DIM := Color("#4d6f8c")
const FORWARD := preload("res://assets/gui/glass/forward.png")


static func pane(parent: Control, rect: Rect2, light := SKY, more := {}) -> GlassPane:
	var plate := GlassPane.new(rect, {"corner": 15.0, "reach": 44.0, "light": light}.merged(more, true))
	parent.add_child(plate)
	return plate


## Lettering around `middle`.
static func centered(parent: Control, words: String, middle: float, y: float, fs: int, color := Kit.PAPER, tracking := 0, room := 0.0) -> Label:
	var label := Kit.lettering(parent, words, Vector2(0, y), fs, color, tracking, room)
	label.position.x = middle - label.size.x * 0.5
	return label


## A quiet button. With `hot` its line and letters have that colour.
static func key(parent: Control, words: String, rect: Rect2, fs := 16, icon: Texture2D = null, hot := Color.TRANSPARENT) -> Button:
	var button := Button.new()
	button.text = words
	button.icon = icon
	button.focus_mode = Control.FOCUS_NONE
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	GlassKey.dress(button, fs)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT if not words.is_empty() else HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_constant_override("icon_max_width", 20)
	button.add_theme_constant_override("h_separation", 7)
	if hot.a > 0.0:
		_heat(button, hot)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		button.get_theme_stylebox(state).content_margin_left = 12.0 if icon != null and not words.is_empty() else 0.0
	TapFeel.give(button, Vector2(0, -2))
	parent.add_child(button)
	button.position = rect.position
	button.size = rect.size
	return button


static func _heat(button: Button, hot: Color) -> void:
	for state: String in ["normal", "hover"]:
		var look := GlassKey.make(Color(hot, 0.95), Color(hot.darkened(0.72 if state == "normal" else 0.55), 0.92))
		look.set_content_margin_all(0)
		button.add_theme_stylebox_override(state, look)
	for name in ["font_color", "font_hover_color"]:
		button.add_theme_color_override(name, hot.lightened(0.45))


## A line to type in.
static func field(parent: Control, hint: String, rect: Rect2, fs: int, tracking := 0) -> LineEdit:
	var line := LineEdit.new()
	line.placeholder_text = hint
	line.caret_blink = true
	line.context_menu_enabled = false
	line.add_theme_font_override("font", Kit.Art._type(tracking))
	line.add_theme_font_size_override("font_size", fs)
	for state: String in ["normal", "focus", "read_only"]:
		var look := GlassKey.make(Color(SKY, 0.95) if state == "focus" else GlassKey.LINE, Color(0.0, 0.0, 0.0, 0.0) if state == "focus" else Color(0.014, 0.036, 0.072, 0.92))
		look.set_content_margin_all(4)
		look.content_margin_left = 14
		look.content_margin_right = 14
		line.add_theme_stylebox_override(state, look)
	line.add_theme_color_override("font_color", Kit.PAPER)
	line.add_theme_color_override("font_uneditable_color", Kit.PAPER)
	line.add_theme_color_override("font_placeholder_color", Kit.MUTED)
	line.add_theme_color_override("caret_color", SKY)
	line.add_theme_color_override("selection_color", Color(SKY, 0.35))
	parent.add_child(line)
	line.position = rect.position
	line.size = rect.size
	return line


## Bars as on a telephone, their foot at `at`.
class Bars extends Control:
	var line := 4:
		set(value):
			line = value
			queue_redraw()

	func _init(at: Vector2, p_line: int) -> void:
		position = at
		line = p_line
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var tint := LobbyKit.GREEN if line > 2 else LobbyKit.GOLD if line > 0 else LobbyKit.CORAL
		for i in 4:
			var high := 5.0 + i * 4.0
			var bar := PackedVector2Array([Vector2(i * 6.0 + 1.0, -high), Vector2(i * 6.0 + 4.8, -high), Vector2(i * 6.0 + 3.8, 0), Vector2(i * 6.0, 0)])
			draw_colored_polygon(bar, tint if i < line else Color(0.55, 0.72, 0.88, 0.28))


## The tick of somebody who is ready.
class Tick extends Control:
	var _radius := 17.0

	func _init(middle: Vector2, radius: float) -> void:
		position = middle
		_radius = radius
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_circle(Vector2.ZERO, _radius, Color(LobbyKit.GREEN.darkened(0.62), 0.95), true, -1.0, true)
		draw_circle(Vector2.ZERO, _radius, LobbyKit.GREEN, false, 1.6, true)
		draw_polyline(PackedVector2Array([Vector2(-0.46, 0.02) * _radius, Vector2(-0.12, 0.38) * _radius, Vector2(0.50, -0.36) * _radius]), Color("#eafff5"), _radius * 0.24, true)


## Darkens the edges of the stage, so that plates and letters stand out on it.
class Shade extends ColorRect:
	const CODE := "shader_type canvas_item;
uniform float foot = 0.62;
void fragment() {
	float a = max(foot * smoothstep(0.60, 1.0, UV.y) + 0.55 * smoothstep(0.30, 0.0, UV.y), 0.35 * smoothstep(0.24, 0.5, abs(UV.x - 0.5)));
	COLOR = vec4(0.004, 0.014, 0.035, a);
}"

	func _init() -> void:
		var shader := Shader.new()
		shader.code = CODE
		material = GlassKit.paint(shader, {})
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
