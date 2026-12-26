class_name WordTabs
extends Control
## Words in a row to choose from, on a rail or over a board; the chosen one is golden and underlined.

signal picked(index: int)

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
var chosen := -1
var _air := 38.0
var _fs := 21
var _words: Array[Button] = []
var _line := ColorRect.new()


func _init(fs := 21, air := 38.0) -> void:
	_fs = fs
	_air = air
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line.color = LobbyKit.GOLD
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line.size.y = 3.0
	add_child(_line)


## `room`: words that do not fit into this width are left out.
func show_words(words: Array, now := 0, room := 0.0) -> void:
	for word in _words:
		word.queue_free()
	_words.clear()
	var x := 0.0
	var font := Kit.Art._type(1)
	for i in words.size():
		var wide := ceilf(font.get_string_size(words[i], HORIZONTAL_ALIGNMENT_LEFT, -1, _fs).x)
		if room > 0.0 and x + wide > room:
			break
		var word := Button.new()
		word.text = words[i]
		word.name = str(words[i]).capitalize().replace(" ", "")
		word.focus_mode = Control.FOCUS_NONE
		word.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			word.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		word.add_theme_font_override("font", font)
		word.add_theme_font_size_override("font_size", _fs)
		add_child(word)
		word.position = Vector2(x - _air * 0.5, 0)
		word.size = Vector2(wide + _air, 40.0)
		word.pressed.connect(_press.bind(i))
		_words.append(word)
		x += wide + _air
	size = Vector2(maxf(0.0, x - _air), 40.0)
	chosen = -1
	pick(now, true)


## How many words there was room for.
func count() -> int:
	return _words.size()


func _press(index: int) -> void:
	pick(index)
	picked.emit(index)


## Without telling anybody. -1: none of them.
func pick(index: int, at_once := false) -> void:
	chosen = index if index < _words.size() else -1
	for i in _words.size():
		var on := i == chosen
		_words[i].add_theme_color_override("font_color", LobbyKit.GOLD if on else Kit.SOFT)
		for state in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			_words[i].add_theme_color_override(state, LobbyKit.GOLD if on else Kit.PAPER)
	_line.visible = chosen >= 0
	if chosen < 0:
		return
	var word := _words[chosen]
	var to := Rect2(word.position + Vector2(_air * 0.5, 36.0), Vector2(word.size.x - _air, 3.0))
	if at_once or not is_inside_tree():
		_line.position = to.position
		_line.size = to.size
		return
	var way := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	way.tween_property(_line, "position", to.position, 0.18)
	way.tween_property(_line, "size", to.size, 0.18)
