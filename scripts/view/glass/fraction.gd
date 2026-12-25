class_name Fraction
extends Control
## WIP: draws the text of a label such as "8/11" with a large first number. The label keeps
## text and place and is itself not to be seen.

var _source: Label
var _large := 0
var _small := 0
var _tint: Color
var _rest: Color


func _init(source: Label, large: int, small: int, tint: Color, rest: Color) -> void:
	_source = source
	_large = large
	_small = small
	_tint = tint
	_rest = rest
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	source.add_child(self)
	source.draw.connect(queue_redraw)


func _draw() -> void:
	var font := preload("res://scripts/view/turn/turn_art.gd")._type(0)
	var parts := _source.text.split("/", true, 1)
	# The base line of a label that is as high as the large number.
	var y := _source.size.y * 0.5 + (font.get_ascent(_large) - font.get_descent(_large)) * 0.5
	draw_string(font, Vector2(0, y), parts[0], HORIZONTAL_ALIGNMENT_LEFT, -1, _large, _tint)
	if parts.size() > 1:
		draw_string(font, Vector2(font.get_string_size(parts[0], HORIZONTAL_ALIGNMENT_LEFT, -1, _large).x + 2.0, y), "/" + parts[1], HORIZONTAL_ALIGNMENT_LEFT, -1, _small, _rest)
