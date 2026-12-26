class_name GoButton
extends Button
## The one golden button of a screen. While something is missing it is dark and says what.

const SHADER := preload("res://scripts/view/menu/menu_entry.gdshader")
const FORWARD := preload("res://assets/gui/glass/forward.png")
const PAD := 24.0
var _words: Label
var _arrow := TextureRect.new()
var _paint: ShaderMaterial


func _init(rect: Rect2) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	position = rect.position
	size = rect.size
	pivot_offset = rect.size * 0.5
	var plate := ColorRect.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paint = GlassKit.paint(SHADER, {"dim": rect.size})
	plate.material = _paint
	plate.position = -Vector2.ONE * PAD
	plate.size = rect.size + Vector2.ONE * PAD * 2.0
	add_child(plate)
	_words = GlassKit.lettering(self, "", Vector2.ZERO, 66)
	_arrow.texture = FORWARD
	_arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_arrow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_arrow.modulate = MenuEntry.INK
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_arrow)
	_arrow.size = Vector2.ONE * 34.0
	_arrow.position = Vector2(rect.size.x - 57.0, rect.size.y * 0.5 - 17.0)
	mouse_entered.connect(_light.bind(1.08))
	mouse_exited.connect(_light.bind(1.0))
	TapFeel.give(self, Vector2(0, -3))


func _light(value: float) -> void:
	if not disabled:
		create_tween().tween_property(self, "modulate", Color(value, value, value), 0.1)


func say(words: String, ready: bool) -> void:
	disabled = not ready
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if ready else Control.CURSOR_ARROW
	modulate = Color.WHITE
	_arrow.visible = ready
	_paint.set_shader_parameter("pick", 1.0 if ready else 0.0)
	var hot := MenuEntry.HOT if ready else MenuEntry.SKY
	_paint.set_shader_parameter("hot", Vector3(hot.r, hot.g, hot.b))
	var font := GlassKit.Art._type(0)
	var fs := TableStyle.fit(words, font, 66 if ready else 45, size.x - (108.0 if ready else 76.0))
	_words.text = words
	_words.add_theme_font_size_override("font_size", fs)
	_words.add_theme_color_override("font_color", MenuEntry.INK if ready else GlassKit.SOFT)
	_words.reset_size()
	_words.position = Vector2(34.0 if ready else 50.0, (size.y - _words.size.y) * 0.5 - 2.0)
