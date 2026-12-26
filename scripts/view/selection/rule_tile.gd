class_name RuleTile
extends Control
## One additional rule: a picture, its name, and whether it holds. Some come in levels.

signal looked
signal toggled(level: int)
signal print_wanted

var rule := ""
## 0: off, otherwise 1 or the level.
var level := 0
var _picture: Texture2D
var _rows: PackedStringArray
var _levels: Array = []
var _rise := 0.0
var _over := false


func _init(id: String, picture: Texture2D, caption: String, levels: Array, rect: Rect2) -> void:
	rule = id
	name = id.capitalize().replace(" ", "")
	_picture = picture
	_rows = caption.split("|")
	_levels = levels
	position = rect.position
	size = rect.size
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_entered.connect(func() -> void:
		_over = true
		z_index = 1
		looked.emit())
	mouse_exited.connect(func() -> void:
		_over = false
		z_index = 0)


func hold(value: int) -> void:
	level = value
	queue_redraw()


func _process(delta: float) -> void:
	var to := 1.0 if _over else 0.0
	if not is_equal_approx(_rise, to):
		_rise = move_toward(_rise, to, delta * 8.0)
		queue_redraw()


func _key(index: int) -> Rect2:
	var wide := 44.0
	return Rect2(size.x * 0.5 - (_levels.size() * (wide + 6.0) - 6.0) * 0.5 + index * (wide + 6.0), size.y - 47.0, wide, 32.0)


func _sign() -> Vector2:
	return Vector2(24.0, 24.0)


func _gui_input(event: InputEvent) -> void:
	var press := event as InputEventMouseButton
	if press == null or not press.pressed or press.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return
	accept_event()
	if press.button_index == MOUSE_BUTTON_RIGHT or press.position.distance_to(_sign()) < 18.0:
		print_wanted.emit()
		return
	for i in _levels.size():
		if _key(i).grow(3.0).has_point(press.position):
			toggled.emit(0 if level == i + 1 else i + 1)
			return
	toggled.emit(0 if level > 0 else 1)


func _get_tooltip(at: Vector2) -> String:
	return "Karte ansehen (Rechtsklick)" if at.distance_to(_sign()) < 18.0 else ""


func _draw() -> void:
	var on := level > 0
	var box := Rect2(Vector2.ZERO, size).grow_individual(6.0 * _rise, 12.0 * _rise, 6.0 * _rise, 6.0 * _rise)
	var cut := minf(box.size.x, box.size.y) * 0.115
	var points := GlassKey.outline(box, cut)
	var shape := _picture.get_size().aspect()
	var part := Vector2(minf(1.0, box.size.aspect() / shape), minf(1.0, shape / box.size.aspect()))
	var uv := PackedVector2Array()
	for point in points:
		uv.append(Vector2(0.5 - part.x * 0.5, 0.0) + (point - box.position) / box.size * part)
	var bright := 1.0 if on else lerpf(0.42, 0.72, _rise)
	draw_polygon(points, PackedColorArray([Color(bright, bright, bright)]), uv, _picture)
	# It gets darker towards the name, and is dark below it.
	var high := 52.0 + 27.0 * (_rows.size() - 1) + (46.0 if not _levels.is_empty() else 0.0)
	var night := Color(0.006, 0.020, 0.050, 0.93)
	var clear := Color(night, 0.0)
	var top := box.end.y - high * 1.75
	var foot := box.end.y - high * 0.72
	draw_polygon(PackedVector2Array([Vector2(box.position.x, top), Vector2(box.end.x, top), Vector2(box.end.x, foot), Vector2(box.position.x, foot)]), PackedColorArray([clear, clear, night, night]))
	draw_colored_polygon(PackedVector2Array([Vector2(box.position.x, foot), Vector2(box.end.x, foot), box.end - Vector2(0, cut), box.end - Vector2(cut, 0), Vector2(box.position.x, box.end.y)]), night)
	for i in _rows.size():
		_centred(_rows[i], Vector2(size.x * 0.5, size.y - high + 26.0 + i * 27.0), 26, GlassKit.PAPER if on or _over else GlassKit.SOFT)
	for i in _levels.size():
		var here := i + 1 == level
		var key := GlassKey.outline(_key(i), 6.0)
		draw_colored_polygon(key, Color("#ffc22e") if here else Color(0.10, 0.20, 0.31, 0.95))
		key.append(key[0])
		draw_polyline(key, Color(0.55, 0.85, 1.0, 0.45), 1.2, true)
		_centred(_levels[i], _key(i).get_center(), 20, FaceGrid.INK if here else GlassKit.SOFT)
	points.append(points[0])
	if _rise > 0.0:
		for i in 6:
			draw_polyline(points, Color(1.0, 0.80, 0.30, 0.11 * _rise), 5.0 + i * 3.5, true)
	var edge := FaceGrid.GOLD if on else Color(0.50, 0.90, 1.0, 0.38)
	draw_polyline(points, edge.lerp(FaceGrid.PALE_GOLD, _rise), lerpf(2.4 if on else 1.3, 3.0, _rise), true)
	if on:
		var at := Vector2(size.x - 24.0, 24.0)
		draw_circle(at, 14.0, Color("#ffc22e"), true, -1.0, true)
		draw_polyline(PackedVector2Array([at + Vector2(-6.4, 0.3), at + Vector2(-1.7, 5.3), at + Vector2(7.0, -5.0)]), FaceGrid.INK, 3.6, true)
	if _rise > 0.5:
		draw_circle(_sign(), 14.6, Color(0.01, 0.03, 0.07, 0.86), true, -1.0, true)
		for i in 2:
			draw_set_transform(_sign() + Vector2(-2.6 + i * 4.6, 0.8 - i * 0.4), deg_to_rad(-14.0 + i * 24.0))
			draw_rect(Rect2(-4.6, -6.8, 9.2, 13.6), Color(0.01, 0.03, 0.07))
			draw_rect(Rect2(-4.6, -6.8, 9.2, 13.6), FaceGrid.PALE_GOLD, false, 1.6, true)
		draw_set_transform(Vector2.ZERO)


func _centred(words: String, middle: Vector2, fs: int, color: Color) -> void:
	var font := GlassKit.Art._type(0)
	var dim := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	draw_string(font, Vector2(middle.x - dim.x * 0.5 - fs * 0.04, middle.y + fs * 0.36), words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
