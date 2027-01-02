class_name FaceGrid
extends Control
## Pictures to choose from, all drawn by this one control: the faces in the band of the selection
## and on its board, the places of a match. The one under the pointer comes forward in golden light
## and carries two signs, for favourites and for its cards.

## The pointer or the keyboard is on `id`; "" when it has left.
signal looked(id: String)
signal chosen(id: String)
signal inspected(id: String)
signal starred(id: String)

const GOLD := Color("#ffc94a")
const PALE_GOLD := Color("#ffe9a8")
const INK := Color("#1d1300")
const SIGN := 14.6
## Between two tiles of a board.
const AIR := Vector2(6.4, 6.5)
## Columns of a board: as few as possible so that all are seen, never more than that.
const COLUMNS := Vector2i(9, 26)

## Of an id: its picture (null while it is still loaded), the turn of the hero on the table (0: he is
## not there), whether it is a favourite, whether it is switched off.
var picture_of := Callable()
var number_of := Callable()
var starred_of := Callable()
var off_of := Callable()
## Told which pictures in sight are not there yet, so that they come first.
var missed := Callable()
var ids: Array = []
var lit := ""
## The one that is taken for good, with a golden edge and a tick.
var picked := ""
var light := Color("#80e6ff")
var with_signs := true
## How bright the others are while nobody is looked at, and while somebody is.
var calm := 0.94
var dimmed := 0.58
## The part of a picture that is shown: all of its width times `zoom` from above, or `part`.
var zoom := 1.0
var part := Rect2()
var tile := Vector2(97, 134)
var step := Vector2(105, 134)
## How far the lit one grows to the left, up, right and down.
var growth := Vector4(8, 32, 8, -12)
var columns := 10
var band := true
var _first := 0
var _offset := 0.0
var _rise := {}
var _dark := 0.0
var _missing: Array[String] = []
## The lit one was reached with the arrow keys, so that Enter means it.
var _walked := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_CLICK
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_exited.connect(_leave)


## Another list. In a band the old place stays, as far as there is one.
func show_ids(next: Array) -> void:
	ids = next
	if not lit.is_empty() and lit not in ids:
		lit = ""
	_first = clampi(_first, 0, _last_first())
	_offset = minf(_offset, float(_last_first()))
	queue_redraw()


## A board of this size for as many as there are; tiles are `shape` wide to one high, at most
## `widest` wide.
func fit_board(room: Vector2, shape: float, widest: float) -> void:
	band = false
	size = room
	for count in range(COLUMNS.x, COLUMNS.y + 1):
		columns = count
		tile.x = minf(room.x / count - AIR.x, widest)
		tile.y = tile.x / shape
		step = tile + AIR
		if ceilf(float(ids.size()) / count) * step.y - AIR.y <= room.y:
			break
	growth = Vector4(tile.x * 0.155, tile.y * 0.155, tile.x * 0.155, tile.y * 0.155)
	_first = clampi(_first, 0, _last_first())
	queue_redraw()


func _in_sight() -> int:
	return maxi(1, int((size.x + 1.0 - tile.x) / step.x) + 1) if band else maxi(1, int((size.y + 1.0 - tile.y) / step.y) + 1)


## The furthest the list goes: tiles of a band, rows of a board.
func _last_first() -> int:
	var all := ids.size() if band else ceili(float(ids.size()) / columns)
	return maxi(0, all - _in_sight())


func scroll_by(amount: int) -> void:
	_first = clampi(_first + amount, 0, _last_first())


## Brings one into sight.
func reveal(id: String) -> void:
	var at := ids.find(id)
	if at < 0:
		return
	var line := at if band else floori(float(at) / columns)
	_first = clampi(_first, line - _in_sight() + 1, line)


func rect_of(index: int) -> Rect2:
	if band:
		return Rect2(Vector2((index - _offset) * step.x, 0), tile)
	return Rect2(Vector2((index % columns) * step.x, (floori(float(index) / columns) - _offset) * step.y), tile)


func _grown(index: int) -> Rect2:
	var rise: float = _rise.get(ids[index], 0.0)
	return rect_of(index).grow_individual(growth.x * rise, growth.y * rise, growth.z * rise, growth.w * rise)


## How much of a tile is still in sight: those that leave fade out.
func _seen(index: int) -> float:
	var line := float(index) if band else floorf(float(index) / columns)
	var at := line - _offset
	return clampf(minf(at + 1.0, _in_sight() - at), 0.0, 1.0)


func index_at(point: Vector2) -> int:
	var now := ids.find(lit)
	# The lit one keeps the pointer up to its signs.
	if now >= 0 and _grown(now).grow_individual(-growth.x + 2.0, 0.0, -growth.z + 2.0, 0.0).has_point(point):
		return now
	for i in _window():
		if rect_of(i).grow(AIR.x * 0.5).has_point(point) and _seen(i) > 0.5:
			return i
	return -1


func _window() -> Array:
	var from := maxi(0, floori(_offset) - 1) * (1 if band else columns)
	var to := mini(ids.size(), (ceili(_offset) + _in_sight() + 1) * (1 if band else columns))
	return range(from, to)


func look_at_one(id: String) -> void:
	if id == lit:
		return
	lit = id
	if not id.is_empty() and not _rise.has(id):
		_rise[id] = 0.0
	queue_redraw()
	looked.emit(id)


func _leave() -> void:
	look_at_one("")


# ---------------------------------------------------------------- hands

func _sign_at(point: Vector2) -> String:
	var now := ids.find(lit)
	if not with_signs or now < 0:
		return ""
	var box := _grown(now)
	# On the small tiles of a full board the signs reach almost to the middle, which is the face.
	var reach := minf(SIGN + 2.0, point.distance_to(box.get_center()))
	if point.distance_to(box.position + Vector2(20, 22)) <= reach:
		return "star"
	return "cards" if point.distance_to(Vector2(box.end.x - 21.0, box.position.y + 21.0)) <= reach else ""


func _has_point(point: Vector2) -> bool:
	if Rect2(Vector2.ZERO, size).has_point(point):
		return true
	var now := ids.find(lit)
	return now >= 0 and _grown(now).has_point(point)


func _get_tooltip(at: Vector2) -> String:
	return {"star": "Favorit (F)", "cards": "Karten ansehen (Rechtsklick)"}.get(_sign_at(at), "")


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_walked = false
		var index := index_at(event.position)
		look_at_one(ids[index] if index >= 0 else "")
	elif event is InputEventMouseButton and event.pressed:
		_press(event)
	elif event is InputEventKey and event.pressed:
		_walk(event)


func _press(event: InputEventMouseButton) -> void:
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT:
			scroll_by(-3 if band else -1)
		MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT:
			scroll_by(3 if band else 1)
		MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
			var index := index_at(event.position)
			if index < 0:
				return
			look_at_one(ids[index])
			var sign_of := _sign_at(event.position)
			if event.button_index == MOUSE_BUTTON_RIGHT or sign_of == "cards":
				inspected.emit(ids[index])
			elif sign_of == "star":
				starred.emit(ids[index])
				queue_redraw()
			else:
				chosen.emit(ids[index])
		_:
			return
	accept_event()


func _walk(event: InputEventKey) -> void:
	if event.is_action_pressed("ui_accept", true) and event.keycode != KEY_SPACE:
		if _walked and not lit.is_empty():
			chosen.emit(lit)
			accept_event()
		return
	var way := int(event.is_action_pressed("ui_right", true)) - int(event.is_action_pressed("ui_left", true))
	if not band:
		way += columns * (int(event.is_action_pressed("ui_down", true)) - int(event.is_action_pressed("ui_up", true)))
	if way == 0 or ids.is_empty():
		return
	var next := clampi(ids.find(lit) + way, 0, ids.size() - 1) if not lit.is_empty() else _first * (1 if band else columns)
	_walked = true
	look_at_one(ids[next])
	reveal(ids[next])
	accept_event()


# ---------------------------------------------------------------- pictures

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var moved := false
	for id: String in _rise.keys():
		var to := 1.0 if id == lit else 0.0
		if is_equal_approx(_rise[id], to):
			if to == 0.0:
				_rise.erase(id)
			continue
		_rise[id] = move_toward(_rise[id], to, delta * 9.0)
		moved = true
	if not is_equal_approx(_offset, _first):
		_offset = lerpf(_offset, _first, 1.0 - exp(-delta * 14.0))
		if absf(_offset - _first) < 0.004:
			_offset = _first
		moved = true
	var dark := 0.0 if lit.is_empty() else 1.0
	if not is_equal_approx(_dark, dark):
		_dark = move_toward(_dark, dark, delta * 6.0)
		moved = true
	if moved or (not _missing.is_empty() and Engine.get_process_frames() % 6 == 0):
		if missed.is_valid() and not _missing.is_empty():
			missed.call(_missing)
		queue_redraw()


func _draw() -> void:
	_missing.clear()
	var last := -1
	for i: int in _window():
		if _rise.has(ids[i]):
			last = i if ids[i] == lit or last < 0 else last
			if i != last:
				_tile(i)
		else:
			_tile(i)
	if last >= 0:
		_tile(last)
	if _last_first() > 0 and not band:
		_draw_bar()


## Where a long board is, on its right edge.
func _draw_bar() -> void:
	var all := float(_last_first() + _in_sight())
	var long := size.y * _in_sight() / all
	draw_rect(Rect2(size.x - 3.0, 0, 3.0, size.y), Color(0.55, 0.80, 1.0, 0.16))
	draw_rect(Rect2(size.x - 3.0, size.y * _offset / all, 3.0, long), Color("#80e6ff"))


func _tile(index: int) -> void:
	var id: String = ids[index]
	var seen := _seen(index)
	if seen <= 0.0:
		return
	var rise: float = _rise.get(id, 0.0)
	var box := _grown(index)
	var turn: int = number_of.call(id) if number_of.is_valid() else 0
	var off: bool = off_of.call(id) if off_of.is_valid() else false
	var points := GlassKey.outline(box, minf(box.size.x, box.size.y) * 0.115)
	var picture: Texture2D = picture_of.call(id)
	var bright := lerpf(lerpf(calm, dimmed, _dark), 1.0, rise)
	var tint := Color(0.30, 0.38, 0.50) if turn > 0 and rise < 0.5 else Color.WHITE * (0.17 if off and rise < 0.5 else bright)
	tint.a = seen
	if picture == null:
		_missing.append(id)
		draw_colored_polygon(points, Color(0.03, 0.08, 0.14, 0.9 * seen))
	else:
		draw_polygon(points, PackedColorArray([tint]), _places_on(points, box, picture), picture)
	points.append(points[0])
	if rise > 0.0:
		for i in 6:
			draw_polyline(points, Color(1.0, 0.80, 0.30, 0.11 * rise * seen), 5.0 + i * 3.5, true)
	var edge := Color(light, 0.20 if turn > 0 else 0.38)
	if id == picked:
		edge = GOLD
	edge = edge.lerp(PALE_GOLD, rise)
	edge.a *= seen
	draw_polyline(points, edge, lerpf(2.4 if id == picked else 1.3, 3.0, rise), true)
	if turn > 0:
		_centred(str(turn), box.get_center(), int(box.size.x * 0.46), Color("#ffd05a"), seen)
	if id == picked:
		_tick(Vector2(box.end.x - 17.0, box.end.y - 17.0), 11.0)
	var is_star: bool = starred_of.call(id) if starred_of.is_valid() else false
	if with_signs and rise > 0.5:
		_sign(box.position + Vector2(20, 22))
		if is_star:
			draw_colored_polygon(PackedVector2Array(Glyph.star(box.position + Vector2(20, 22), 9.0).slice(0, 10)), GOLD)
		draw_polyline(PackedVector2Array(Glyph.star(box.position + Vector2(20, 22), 9.0)), PALE_GOLD, 1.7, true)
		_cards(Vector2(box.end.x - 21.0, box.position.y + 21.0))
	elif is_star:
		draw_colored_polygon(PackedVector2Array(Glyph.star(Vector2(box.end.x - 11.0, box.position.y + 12.0), 7.5).slice(0, 10)), Color(GOLD, seen))


func _places_on(points: PackedVector2Array, box: Rect2, picture: Texture2D) -> PackedVector2Array:
	var from := part
	if not from.has_area():
		var shape := picture.get_size().aspect()
		from.size = Vector2(minf(1.0, box.size.aspect() / shape), minf(1.0, shape / box.size.aspect())) * zoom
		from.position = Vector2(0.5 - from.size.x * 0.5, 0.0)
	var uv := PackedVector2Array()
	for point in points:
		uv.append(from.position + (point - box.position) / box.size * from.size)
	return uv


func _centred(words: String, middle: Vector2, fs: int, color: Color, alpha: float) -> void:
	var font := GlassKit.Art._type(0)
	var dim := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	draw_string(font, Vector2(middle.x - dim.x * 0.5 - fs * 0.04, middle.y + fs * 0.36), words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(color, alpha))


func _tick(at: Vector2, radius: float) -> void:
	draw_circle(at, radius, Color("#ffc22e"), true, -1.0, true)
	draw_polyline(PackedVector2Array([at + Vector2(-0.46, 0.02) * radius, at + Vector2(-0.12, 0.38) * radius, at + Vector2(0.50, -0.36) * radius]), INK, radius * 0.26, true)


func _sign(at: Vector2) -> void:
	draw_circle(at, SIGN, Color(0.01, 0.03, 0.07, 0.86), true, -1.0, true)


func _cards(at: Vector2) -> void:
	_sign(at)
	for i in 2:
		draw_set_transform(at + Vector2(-2.6 + i * 4.6, 0.8 - i * 0.4), deg_to_rad(-14.0 + i * 24.0))
		draw_rect(Rect2(-4.6, -6.8, 9.2, 13.6), Color(0.01, 0.03, 0.07))
		draw_rect(Rect2(-4.6, -6.8, 9.2, 13.6), PALE_GOLD, false, 1.6, true)
	draw_set_transform(Vector2.ZERO)
