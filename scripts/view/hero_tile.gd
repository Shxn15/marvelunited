extends "res://scripts/view/portrait_button.gd"
## Compact portrait for the five-column roster, sharing input and favorites
## with the gallery and villain tiles.
const Draft := preload("res://scripts/view/hero_skin.gd")
var showing := false
var foe := false
var _lines: PackedStringArray


func enable_favorite(active: bool) -> void:
	super.enable_favorite(active)
	_favorite_button.position = Vector2(2, 2)
	_favorite_button.size = Vector2(23, 23)
	_favorite_button.add_theme_font_size_override("font_size", 17)
	_favorite_button.add_theme_constant_override("outline_size", 4)
	_favorite_button.add_theme_color_override("font_outline_color", Draft.INK)
	_favorite_button.focus_mode = Control.FOCUS_NONE
	_lines = _wrap(actor_name)
	_update_star()


func _wrap(caption: String) -> PackedStringArray:
	var lines := PackedStringArray([caption])
	var best := Draft.bold.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	if best <= size.x - 6:
		return lines
	for i in range(1, caption.length()-1):
		if caption[i] != " " and caption[i] != "-":
			continue
		var first := caption.left(i+1).strip_edges()
		var second := caption.substr(i+1)
		var width := maxf(Draft.bold.get_string_size(first).x, Draft.bold.get_string_size(second).x)
		if width < best:
			lines = PackedStringArray([first, second])
			best = width
	return lines


func set_favorite(active: bool) -> void:
	super.set_favorite(active)
	_update_star()


func _update_star() -> void:
	if is_instance_valid(_favorite_button):
		_favorite_button.visible = _favorite_button.text == "★" or is_hovered() or has_focus() or showing


func _draw() -> void:
	_update_star()
	var hot := showing or is_hovered() or has_focus()
	var ink := Draft.WINE if foe else Draft.INK
	var rim := Draft.GOLD if chosen else Draft.WHITE if hot else (Draft.RUBY_RIM if foe else Draft.RIM)
	var box := Rect2(Vector2.ZERO, size)
	draw_colored_polygon(Draft.shape(Rect2(Vector2(1, 3), size), 15), ink)
	draw_colored_polygon(Draft.shape(box, 15), rim)
	var inside := box.grow(-3 if hot or chosen else -1)
	draw_colored_polygon(Draft.shape(inside, 13), ink)
	if portrait:
		Draft.photo(self, inside, portrait)
	var rows := _lines.size()
	var baseline := size.y - 7
	var y := baseline - 14 * rows
	var strip := Draft.shape(Rect2(inside.position.x, y - 14, inside.size.x, inside.end.y - y + 14), 12)
	var colors := PackedColorArray()
	for p in strip:
		colors.append(Color(ink, clampf((p.y-y+14)/17, 0, 0.94)))
	draw_polygon(strip, colors)
	for i in rows:
		Draft.text(self, Draft.bold, Vector2(3, baseline - (rows-i-1)*13), _lines[i], 14, size.x-6, Draft.GOLD if chosen else Draft.WHITE, true)
	if chosen:
		draw_colored_polygon(PackedVector2Array([Vector2(size.x-28,0), Vector2(size.x,0), Vector2(size.x,22), Vector2(size.x-22,22)]), Draft.GOLD)
		if foe:
			draw_polyline(PackedVector2Array([Vector2(size.x-18,10),Vector2(size.x-13,15),Vector2(size.x-5,6)]),ink,2.7,true)
		else:
			Draft.text(self, Draft.bold, Vector2(size.x-23,17), str(order), 17, 22, ink, true)
