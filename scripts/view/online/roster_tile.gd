class_name RosterTile
extends Control
## One hero or opponent in the list of the online lobby (ActorTray): the picture between the cut
## corners of the glass, the name, a star for a favourite, and who has taken it.

signal chosen
signal starred
signal meant

const SIZE := Vector2(92, 118)
const CUT := 11.0
const DARK := Color(0.01, 0.03, 0.07)

var id := ""
var picture: Texture2D
var title := ""
var favorite := false
## On show at the moment.
var shown := false
## The player who has it, "" for nobody.
var owner_name := ""


func _init(p_id: String, p_title: String) -> void:
	id = p_id
	name = p_id
	title = p_title.to_upper()
	size = SIZE
	custom_minimum_size = SIZE
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed:
		return
	if click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		(meant if click.double_click else chosen).emit()
	elif click.button_index == MOUSE_BUTTON_RIGHT:
		accept_event()
		starred.emit()


func _make_custom_tooltip(for_text: String) -> Object:
	return TableStyle.readable_tooltip(for_text)


func _draw() -> void:
	var over := Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position()) and owner_name.is_empty()
	var points := GlassKey.outline(Rect2(Vector2.ZERO, size), CUT)
	if picture == null:
		draw_colored_polygon(points, Color(0.05, 0.10, 0.17, 0.9))
	else:
		_draw_picture(points, over)
	_draw_name()
	points.append(points[0])
	if shown:
		for i in 5:
			draw_polyline(points, Color(LobbyKit.SKY, 0.10), 5.0 + i * 3.0, true)
	draw_polyline(points, Color("#dffaff") if shown else Color(LobbyKit.SKY, 0.95 if over else 0.42 if owner_name.is_empty() else 0.24), 2.6 if shown else 1.4, true)
	var font := GlassKit.Art._type(0)
	if not owner_name.is_empty():
		var words := owner_name.to_upper()
		var fs := TableStyle.fit(words, font, 16, size.x - 10.0)
		draw_rect(Rect2(0, size.y * 0.44 - 14.0, size.x, 24), Color(DARK, 0.88))
		draw_string(font, Vector2((size.x - font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x) * 0.5, size.y * 0.44 + 4.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, LobbyKit.GREEN)
	elif favorite:
		_draw_star(Vector2(size.x - 14.0, 14.0), 8.0)


## The upper part of the portrait, where the face is.
func _draw_picture(points: PackedVector2Array, over: bool) -> void:
	var shape := picture.get_size().aspect()
	var part := Vector2(minf(1.0, size.aspect() / shape), minf(1.0, shape / size.aspect()))
	var uv := PackedVector2Array()
	for point in points:
		uv.append(Vector2(0.5 - part.x * 0.5, 0.0) + point / size * part)
	var tint := Color(0.36, 0.42, 0.52) if not owner_name.is_empty() else Color.WHITE if over or shown else Color(0.90, 0.92, 0.95)
	draw_polygon(points, PackedColorArray([tint]), uv, picture)


func _draw_name() -> void:
	var foot := PackedVector2Array([Vector2(0, size.y - 44), Vector2(size.x, size.y - 44), Vector2(size.x, size.y - CUT), Vector2(size.x - CUT, size.y), Vector2(0, size.y)])
	draw_polygon(foot, PackedColorArray([Color(DARK, 0.0), Color(DARK, 0.0), Color(DARK, 0.95), Color(DARK, 0.95), Color(DARK, 0.95)]))
	var font := GlassKit.Art._type(0)
	var lines := _lines(font)
	var fs := 15
	for line in lines:
		fs = mini(fs, TableStyle.fit(line, font, 15, size.x - 12.0))
	for i in lines.size():
		var wide := font.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2((size.x - wide) * 0.5, size.y - 8.0 - (lines.size() - 1 - i) * 13.0), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			GlassKit.PAPER if owner_name.is_empty() else Color("#7f93aa"))


## A long name takes two lines, as even as its words allow.
func _lines(font: Font) -> PackedStringArray:
	if font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x <= size.x - 12.0 or not " " in title:
		return PackedStringArray([title])
	var best := PackedStringArray([title])
	var least := INF
	for i in range(1, title.length() - 1):
		if title[i] == " ":
			var halves := PackedStringArray([title.left(i), title.substr(i + 1)])
			var wide := maxf(font.get_string_size(halves[0]).x, font.get_string_size(halves[1]).x)
			if wide < least:
				least = wide
				best = halves
	return best


func _draw_star(at: Vector2, radius: float) -> void:
	var star := PackedVector2Array()
	for i in 10:
		star.append(at + Vector2.UP.rotated(TAU * i / 10.0) * (radius if i % 2 == 0 else radius * 0.45))
	draw_colored_polygon(star, LobbyKit.GOLD)
	star.append(star[0])
	draw_polyline(star, Color(DARK, 0.8), 1.2, true)
