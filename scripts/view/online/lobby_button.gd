class_name LobbyButton
extends Button
## The large button of a window in the online lobby: full of colour when it is time to press it,
## dark with what is still missing before. Its own text is only there for tests and readers.

enum Look {GOLD, GREEN, OPEN, OFF}

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const INK := Color("#1d1300")

var look := Look.GOLD
var _pane: GlassPane
var _title: Label
var _under: Label
var _sign: TextureRect
var _fs := 30
var _shown := ""


func _init(parent: Control, rect: Rect2, fs: int) -> void:
	_fs = fs
	clip_text = true
	focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for name in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
		add_theme_color_override(name, Color.TRANSPARENT)
	_pane = LobbyKit.pane(self, Rect2(Vector2.ZERO, rect.size))
	_title = Kit.lettering(self, "", Vector2.ZERO, fs)
	_under = Kit.lettering(self, "", Vector2.ZERO, 16, Kit.PAPER, 1)
	_sign = HudSkin.picture(self, LobbyKit.FORWARD, Rect2(rect.size.x - 46, rect.size.y * 0.5 - 12, 24, 24))
	parent.add_child(self)
	position = rect.position
	size = rect.size
	draw.connect(_paint)
	TapFeel.give(self, Vector2(0, -3), 1.35)


## OPEN and OFF cannot be pressed.
func say(p_look: Look, words: String, under := "") -> void:
	look = p_look
	text = words
	_under.text = under
	disabled = look in [Look.OPEN, Look.OFF]
	mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
	_shown = ""
	queue_redraw()


func _paint() -> void:
	var over := is_hovered() and not disabled
	var stamp := "%s %s %s" % [text, look, over]
	if stamp == _shown:
		return
	_shown = stamp
	var light: Color = [Color("#fff0b8"), LobbyKit.GREEN, LobbyKit.CORAL, LobbyKit.DIM][look]
	var body: Color = [Color("#e2a71e"), Color(0.02, 0.34, 0.215), Color(0.036, 0.050, 0.090), Color(0.036, 0.060, 0.100)][look]
	var paper: Color = [INK, Kit.PAPER, Color("#c9d8e6"), Kit.MUTED][look]
	_pane.tune({"light": light, "body": body.lightened(0.10 if over else 0.0), "corner": 16.0, "reach": 50.0, "solid": 0.98})
	_sign.modulate = [INK, Color("#8dffce"), LobbyKit.CORAL, Kit.MUTED][look]
	_sign.visible = look != Look.OFF
	var middle := size.x * 0.5 - (12.0 if _sign.visible else 0.0)
	var font := Kit.Art._type(0)
	var fs := TableStyle.fit(text, font, _fs, size.x - 100.0)
	_title.text = text
	_title.add_theme_font_size_override("font_size", fs)
	_title.add_theme_color_override("font_color", paper)
	_title.reset_size()
	var two := not _under.text.is_empty()
	_title.position = Vector2(middle - _title.size.x * 0.5, (size.y - _title.size.y) * 0.5 - (11.0 if two else 1.0))
	_under.visible = two
	_under.add_theme_font_size_override("font_size", TableStyle.fit(_under.text, Kit.Art._type(1), 16, size.x - 90.0))
	_under.add_theme_color_override("font_color", [INK, Color("#8dffce"), LobbyKit.CORAL, Kit.MUTED][look])
	_under.reset_size()
	_under.position = Vector2(middle - _under.size.x * 0.5, size.y - 31.0)
