extends Control
## One picture to choose: a face in the band, a rule or a place.
var picture: Texture2D
## The turn of the hero who already stands on the table.
var chosen := 0
var lit := false
var dark := 1.0
var light := Color("#80e6ff")
## Smaller: closer to the face.
var zoom := 1.0
## The part to show, instead of the upper middle.
var part := Rect2()
## Its name on it, and whether it is switched on.
var caption := ""
var on := false
## Levels to choose from, and the one chosen (0: none).
var levels: Array = []
var level := 0
## Star and cards: what the mouse finds on it.
var tools := false


func _init(p_picture: Texture2D, rect: Rect2) -> void:
	picture = p_picture
	position = rect.position
	size = rect.size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw() -> void:
	var cut := minf(size.x, size.y) * 0.115
	var points := GlassKey.outline(Rect2(Vector2.ZERO, size), cut)
	var seen := part
	if not seen.has_area():
		var shape := picture.get_size().aspect()
		seen.size = Vector2(minf(1.0, size.aspect() / shape), minf(1.0, shape / size.aspect())) * zoom
		seen.position = Vector2(0.5 - seen.size.x * 0.5, 0.0)
	var uv := PackedVector2Array()
	for p in points:
		uv.append(seen.position + p / size * seen.size)
	var tint := Color(0.30, 0.38, 0.50) if chosen > 0 else Color.WHITE * dark
	tint.a = 1.0
	draw_polygon(points, PackedColorArray([tint]), uv, picture)
	if not caption.is_empty():
		_name()
	points.append(points[0])
	if lit:
		for i in 6:
			draw_polyline(points, Color(1.0, 0.80, 0.30, 0.11), 5.0 + i * 3.5, true)
	var edge := Color("#ffe9a8") if lit else Color("#ffc94a") if on else Color(light, 0.20 if chosen > 0 else 0.38)
	draw_polyline(points, edge, 3.0 if lit else 2.4 if on else 1.3, true)
	if chosen > 0:
		_centred(str(chosen), size * 0.5, int(size.x * 0.46), Color("#ffd05a"))
	if on:
		_tick(Vector2(size.x - 24.0, 24.0), 14.0)
	if tools:
		_star(Vector2(20, 22), 9.0)
		_cards(Vector2(size.x - 21, 21))


func _centred(words: String, middle: Vector2, fs: int, color: Color) -> void:
	var font := GlassKit.Art._type(0)
	var dim := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	draw_string(font, Vector2(middle.x - dim.x * 0.5 - fs * 0.04, middle.y + fs * 0.36), words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


func _name() -> void:
	var rows := caption.split("|")
	var high := 52.0 + 27.0 * (rows.size() - 1) + (46.0 if not levels.is_empty() else 0.0)
	var cut := minf(size.x, size.y) * 0.115
	# It gets darker towards the name, and is dark below it.
	var night := Color(0.006, 0.020, 0.050, 0.93)
	var clear := Color(night, 0.0)
	var top := size.y - high * 1.75
	var foot := size.y - high * 0.72
	draw_polygon(PackedVector2Array([Vector2(0, top), Vector2(size.x, top), Vector2(size.x, foot), Vector2(0, foot)]), PackedColorArray([clear, clear, night, night]))
	draw_colored_polygon(PackedVector2Array([Vector2(0, foot), Vector2(size.x, foot), Vector2(size.x, size.y - cut), Vector2(size.x - cut, size.y), Vector2(0, size.y)]), night)
	for i in rows.size():
		_centred(rows[i], Vector2(size.x * 0.5, size.y - high + 26.0 + i * 27.0), 26, GlassKit.PAPER if on or lit else GlassKit.SOFT)
	for i in levels.size():
		var wide := 44.0
		var x := size.x * 0.5 - (levels.size() * (wide + 6.0) - 6.0) * 0.5 + i * (wide + 6.0)
		var key := GlassKey.outline(Rect2(x, size.y - 47.0, wide, 32.0), 6.0)
		draw_colored_polygon(key, Color("#ffc22e") if i + 1 == level else Color(0.10, 0.20, 0.31, 0.95))
		key.append(key[0])
		draw_polyline(key, Color(0.55, 0.85, 1.0, 0.45), 1.2, true)
		_centred(levels[i], Vector2(x + wide * 0.5, size.y - 31.0), 20, Color("#1d1300") if i + 1 == level else GlassKit.SOFT)


func _tick(at: Vector2, radius: float) -> void:
	draw_circle(at, radius, Color("#ffc22e"), true, -1.0, true)
	draw_polyline(PackedVector2Array([at + Vector2(-0.46, 0.02) * radius, at + Vector2(-0.12, 0.38) * radius, at + Vector2(0.50, -0.36) * radius]), Color("#1d1300"), radius * 0.26, true)


func _star(at: Vector2, radius: float) -> void:
	draw_circle(at, radius * 1.62, Color(0.01, 0.03, 0.07, 0.86), true, -1.0, true)
	var pts := PackedVector2Array()
	for i in 11:
		pts.append(at + Vector2.UP.rotated(TAU * i / 10.0) * (radius if i % 2 == 0 else radius * 0.45))
	draw_polyline(pts, Color("#ffe9a8"), 1.7, true)


func _cards(at: Vector2) -> void:
	draw_circle(at, 14.6, Color(0.01, 0.03, 0.07, 0.86), true, -1.0, true)
	for i in 2:
		draw_set_transform(at + Vector2(-2.6 + i * 4.6, 0.8 - i * 0.4), deg_to_rad(-14.0 + i * 24.0))
		draw_rect(Rect2(-4.6, -6.8, 9.2, 13.6), Color(0.01, 0.03, 0.07))
		draw_rect(Rect2(-4.6, -6.8, 9.2, 13.6), Color("#ffe9a8"), false, 1.6, true)
	draw_set_transform(Vector2.ZERO)
