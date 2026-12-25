class_name EndGlass
extends Button
## WIP "Leiste und Knöpfe aus Glas" (WipSettings.GLASS_HUD): "Zug beenden" shows what is still
## to be played and turns red once nothing is; the action of the place is a green one above it,
## and what takes an action back is a small button beside it. The text of the button stays
## what it always was (EndTurnBubble changes it); here it is only written anew.

enum Kind { TURN, PLACE, BACK }

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const SIZE := Vector2(200, 56)
const SMALL := Vector2(56, 56)
## Room between the small button and the large one.
const GAP := 8.0
const RED := Color("#cc1324")
const DARK := Color(0.036, 0.050, 0.090)
const CORAL := Color("#ff6a70")
const GREEN := Color("#4dffb0")
const MOST := 3

var _kind := Kind.TURN
var _pane := GlassPane.new()
var _title: Label
var _under: Label
var _sign: TextureRect
var _ready_to_end := false
var _shown := ""
## Of the buttons that end the turn, for the small one beside them.
var _column: Container


func _init(kind: Kind, caption: String) -> void:
	_kind = kind
	# Before the text, which would make it wide.
	clip_text = true
	text = caption
	custom_minimum_size = SMALL if kind == Kind.BACK else SIZE
	size = custom_minimum_size
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for name in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
		add_theme_color_override(name, Color.TRANSPARENT)
	add_child(_pane)
	_pane.lay(Rect2(Vector2.ZERO, custom_minimum_size))
	if kind == Kind.BACK:
		_sign = HudSkin.picture(self, preload("res://assets/gui/glass/undo.png"), Rect2(15, 6, 27, 27))
		_title = Kit.lettering(self, "ZURÜCK", Vector2(0, 34), 12, Kit.SOFT)
		_title.position.x = 26.0 - Kit.Art._type(0).get_string_size("ZURÜCK", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x * 0.5
	else:
		_sign = HudSkin.picture(self, preload("res://assets/gui/glass/forward.png"), Rect2(163, 17, 22, 22))
		_title = Kit.lettering(self, "", Vector2(18, 0), 25)
		_under = Kit.lettering(self, "", Vector2(19, 33), 14, CORAL, 1)
	draw.connect(_look)


## `left`: symbol -> how many of them could still be used (TargetHints.unused). With `beside`
## there is a button of the place above, which then is the one to look at.
static func turn(left: Dictionary, beside: bool) -> EndGlass:
	var button := EndGlass.new(Kind.TURN, "ZUG BEENDEN")
	button._ready_to_end = left.is_empty() and not beside
	if not left.is_empty():
		button._under.text = "NOCH"
		var x := 57.0
		var shown := 0
		for symbol: String in Sym.ALL + ["special"]:
			if not left.has(symbol) or shown == MOST:
				continue
			shown += 1
			HudSkin.picture(button, HudSkin.art(symbol + "_sticker"), Rect2(x, 30, 22, 22))
			var amount := int(left[symbol])
			if amount > 1:
				Kit.lettering(button, "×%d" % amount, Vector2(x + 23, 32), 16)
			x += 44.0 if amount > 1 else 28.0
	elif beside:
		button._under.text = "OHNE ORTSAKTION"
	return button


static func place(caption: String) -> EndGlass:
	var button := EndGlass.new(Kind.PLACE, caption + "\n+ ZUG BEENDEN")
	button._under.text = "UND ZUG BEENDEN"
	button._under.add_theme_color_override("font_color", Color("#8dffce"))
	return button


static func back(free: bool) -> EndGlass:
	var button := EndGlass.new(Kind.BACK, "RÜCKGÄNGIG")
	button.disabled = not free
	if not free:
		button.mouse_default_cursor_shape = Control.CURSOR_ARROW
		HudSkin.picture(button, HudSkin.art("lock"), Rect2(36, 4, 16, 16)).modulate = Color("#9fbad2")
	return button


func _look() -> void:
	var over := is_hovered() and not disabled
	var stamp := "%s|%s|%s" % [text, over, button_pressed]
	if stamp == _shown:
		return
	_shown = stamp
	var light := GlassPane.SKY
	var body := DARK
	var tint := Kit.PAPER
	match _kind:
		Kind.BACK:
			light = light if not disabled else Color("#4d6f8c")
			_sign.modulate = Color("#dff6ff") if not disabled else Color("#5f7c97")
			_title.add_theme_color_override("font_color", Kit.SOFT if not disabled else Color("#5f7c97"))
			body = Color(0.040, 0.075, 0.130) if not over else Color(0.090, 0.190, 0.290)
		Kind.PLACE:
			light = GREEN
			body = Color(0.02, 0.34, 0.215).lightened(0.08 if over else 0.0)
			_sign.modulate = Color("#8dffce")
			_write(text.get_slice("\n", 0), 22, 5.0)
		Kind.TURN:
			light = Color("#ffd2cf") if _ready_to_end else CORAL
			body = RED.lightened(0.10 if over else 0.0) if _ready_to_end else Color(0.17, 0.045, 0.075) if over else DARK
			_sign.modulate = tint if _ready_to_end else CORAL
			_write(text, 25, 4.0 if not _under.text.is_empty() else 13.0)
	_pane.tune({"light": light, "body": body, "corner": 14.0, "reach": 12.0 if _kind == Kind.BACK else 34.0, "solid": 0.95 if _kind == Kind.TURN and not _ready_to_end else 0.98})


func _write(words: String, fs: int, y: float) -> void:
	var font := Kit.Art._type(0)
	var fit := TableStyle.fit(words, font, fs, 141.0)
	_title.text = words
	_title.add_theme_font_size_override("font_size", fit)
	_title.reset_size()
	_title.position = Vector2(18, y + (font.get_height(fs) - _title.size.y) * 0.5)


## The small button lies beside the lowest one, outside of their column.
func stand_beside(column: Container) -> void:
	top_level = true
	_column = column
	_stand()


func _stand() -> void:
	for node in _column.get_children():
		if node is EndGlass and node._kind == Kind.TURN:
			global_position = node.global_position - Vector2(size.x + GAP, 0)


func _process(_delta: float) -> void:
	if _column != null and get_parent() == _column:
		_stand()
