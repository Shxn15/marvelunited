extends BaseButton
## Das Bild wird auf das auf zwei Seiten abgerundete Kartenfenster zugeschnitten.
signal inspect
signal favorite_requested
var _favorite_button: Button
var portrait: Texture2D
var actor_name := ""
var order := 0
var chosen := false
var random_tile := false
var _lift: Tween


func setup(id: String, title: String, dimensions: Vector2, load_now := true) -> void:
	var art_path := "res://assets/heroes/%s/turn.webp" % id
	if not ResourceLoader.exists(art_path):
		art_path = "res://assets/textures/turns/%s.webp" % id
	if load_now:
		portrait = load(art_path) if ResourceLoader.exists(art_path) else TableStyle.portrait(id)
	actor_name = title.to_upper()
	custom_minimum_size = dimensions
	size = dimensions
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pivot_offset = size * 0.5
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(_hover.bind(true))
	mouse_exited.connect(_hover.bind(false))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)

func enable_favorite(active: bool) -> void:
	_favorite_button = Button.new()
	_favorite_button.flat = true
	# The menu's full-size button skin would cover the center of small portraits.
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		_favorite_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_favorite_button.add_theme_font_override("font", ThemeDB.fallback_font)
	_favorite_button.position = Vector2(9,8)
	_favorite_button.size = Vector2(29,29)
	_favorite_button.add_theme_font_size_override("font_size",23)
	_favorite_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_favorite_button.pressed.connect(func(): favorite_requested.emit())
	add_child(_favorite_button)
	set_favorite(active)


func set_favorite(active: bool) -> void:
	if not is_instance_valid(_favorite_button):
		return
	# A team tap refreshes both grids. Don't invalidate every button's
	# theme and text layout while the phone waits for the updated team.
	var glyph := "★" if active else "☆"
	if _favorite_button.text == glyph:
		return
	_favorite_button.text = glyph
	var color := TableStyle.GOLD if active else Color.WHITE
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		_favorite_button.add_theme_color_override(state,color)
	_favorite_button.tooltip_text = "Favorit entfernen" if active else "Als Favorit markieren"


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		accept_event()
		inspect.emit()


func _hover(on: bool) -> void:
	if _lift and _lift.is_valid():
		_lift.kill()
	_lift = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_lift.tween_property(self,"scale",Vector2.ONE*(1.042 if on else 1.0),0.14)
	queue_redraw()


func _shape(rect: Rect2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var r := rect.size.x * 0.222
	pts.append(Vector2(rect.end.x,rect.position.y))
	for i in 17:
		pts.append(rect.end - Vector2.ONE*r + Vector2.RIGHT.rotated(PI*i/32.0)*r)
	pts.append(Vector2(rect.position.x,rect.end.y))
	for i in 17:
		pts.append(rect.position + Vector2.ONE*r + Vector2.LEFT.rotated(PI*i/32.0)*r)
	return pts


func _draw() -> void:
	var active := is_hovered() or (has_focus() and get_viewport().gui_get_focus_owner() == self)
	var frame := TableStyle.GOLD if chosen else Color.WHITE if active else TableStyle.LILAC
	var rect := Rect2(0,0,size.x,size.y-32)
	var shadow := rect
	shadow.position += Vector2(2,5)
	draw_colored_polygon(_shape(shadow),Color("#07163699"))
	draw_colored_polygon(_shape(rect),frame)
	draw_colored_polygon(_shape(rect.grow(-6)),TableStyle.INK)
	var picture := rect.grow(-8)
	if random_tile:
		draw_colored_polygon(_shape(picture), Color.BLACK)
		var qfont := TableStyle.name_font
		var qsize := 126
		var baseline := picture.get_center().y + qfont.get_ascent(qsize) * 0.5
		draw_string(qfont, Vector2(0, baseline), "?", HORIZONTAL_ALIGNMENT_CENTER, size.x, qsize, Color.WHITE)
	elif portrait:
		var points := _shape(picture)
		var uvs := PackedVector2Array()
		var ratio := (picture.size.x / picture.size.y) / (portrait.get_size().x / portrait.get_size().y)
		var scale_uv := Vector2(minf(1,ratio),minf(1,1.0/ratio))
		for p in points:
			uvs.append(((p-picture.position)/picture.size - Vector2.ONE*0.5) * scale_uv + Vector2.ONE*0.5)
		draw_colored_polygon(points,Color.WHITE,uvs,portrait)
	if chosen:
		var flag := PackedVector2Array([Vector2(size.x-46,0),Vector2(size.x,0),Vector2(size.x,35),Vector2(size.x-32,35)])
		draw_colored_polygon(flag,TableStyle.GOLD)
		if order > 0:
			draw_string(TableStyle.name_font,Vector2(size.x-32,26),str(order),HORIZONTAL_ALIGNMENT_CENTER,28,24,TableStyle.INK)
		else:
			draw_polyline(PackedVector2Array([Vector2(size.x-27,17),Vector2(size.x-21,23),Vector2(size.x-10,10)]),TableStyle.INK,4,true)
	var font := TableStyle.name_font
	var fs := mini(22,int(22.0*(size.x+4)/font.get_string_size(actor_name,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x))
	var start := Vector2(0,size.y-8)
	draw_string_outline(font,start,actor_name,HORIZONTAL_ALIGNMENT_CENTER,size.x,fs,4,Color("#102456a8"))
	draw_string(font,start,actor_name,HORIZONTAL_ALIGNMENT_CENTER,size.x,fs,TableStyle.GOLD if chosen else Color.WHITE)
