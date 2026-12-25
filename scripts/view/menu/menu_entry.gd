class_name MenuEntry
extends Button
## One entry of the main menu: a slanted light, dark glass that runs out to the right, a title and
## a line below it. The one that is picked is golden.

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const SHADER := preload("res://scripts/view/menu/menu_entry.gdshader")
const FORWARD := preload("res://assets/gui/glass/forward.png")
const SKY := Color("#80e6ff")
const HOT := Color("#ffbf2e")
const INK := Color("#1d1300")
## The plate is larger than the button, for its light.
const PAD := 24.0
static var studio_profile := preload("res://design/studio.tres")

var _plate := ColorRect.new()
var _title: Label
var _line: Label
var _arrow := TextureRect.new()
var _pick := 0.0
var _way: Tween
var _home := Vector2.ZERO


func _init(rect: Rect2, title: String, line: String, fs: int) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_home = rect.position
	position = rect.position
	size = rect.size
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.material = Kit.paint(SHADER, {"dim": rect.size})
	_plate.position = -Vector2.ONE * PAD
	_plate.size = rect.size + Vector2.ONE * PAD * 2.0
	add_child(_plate)
	var high := Kit.Art._type(0).get_height(fs)
	var y := (rect.size.y - high * 0.84 - 21.0) * 0.5 - high * 0.10
	_title = Kit.lettering(self, title, Vector2(50.0, y), fs)
	_line = Kit.lettering(self, line, Vector2(52.0, y + high * 0.90), 17, Kit.SOFT, 1, rect.size.x - 80.0)
	_arrow.texture = FORWARD
	_arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_arrow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.modulate = INK
	add_child(_arrow)
	_arrow.size = Vector2.ONE * 30.0
	_arrow.position = Vector2(rect.size.x - 65.0, rect.size.y * 0.5 - 15.0)
	button_down.connect(func() -> void: _to(0.97))
	button_up.connect(func() -> void: _to(1.0))
	pivot_offset = rect.size * 0.5
	_show_pick(0.0)


func title() -> String:
	return _title.text


## The picked one becomes golden and comes a little forward.
func pick(on: bool, at_once := false) -> void:
	if _way != null:
		_way.kill()
	if at_once:
		_show_pick(1.0 if on else 0.0)
		return
	_way = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_way.tween_method(_show_pick, _pick, 1.0 if on else 0.0, studio_profile.hover_dauer)
	_way.tween_property(self, "position:x", _home.x + (studio_profile.hover_versatz if on else 0.0), studio_profile.hover_dauer)


func _show_pick(value: float) -> void:
	_pick = value
	var paint := _plate.material as ShaderMaterial
	paint.set_shader_parameter("pick", value)
	var hot := SKY.lerp(HOT, value)
	paint.set_shader_parameter("hot", Vector3(hot.r, hot.g, hot.b))
	_title.add_theme_color_override("font_color", Kit.PAPER.lerp(INK, value))
	_line.add_theme_color_override("font_color", Kit.SOFT.lerp(Color(INK, 0.85), value))
	_arrow.modulate.a = value


func _to(value: float) -> void:
	create_tween().tween_property(self, "scale", Vector2.ONE * value, 0.08)
