extends RefCounted
## Shared selection artwork. Burgundy distinguishes the second step without
## tinting the character art, selected gold plates or primary actions.
const Layout := preload("res://scripts/view/selection_layout.gd")
const GOLD := Color("#ffd151")
const PALE := Color("#bddcff")
const WHITE := Color("#f4fcff")
const INK := Color("#041225")
const RIM := Color("#42739c")
const WINE := Color("#1a0812")
const ROSE := Color("#ffd5d1")
const RUBY_RIM := Color("#aa4955")
const SCARLET := Color("#ff493c")
## The gallery uses teal instead of navy; "teal" and "teal_flat" button styles.
const TEAL := Color("#4fe0cf")
const TEAL_TEXT := Color("#d4fbf6")
static var bold := HudSkin.count_font
static var title := _headline()
static var body := TableStyle._font("Manrope-Regular")


static func _headline() -> FontVariation:
	var face := FontVariation.new()
	face.base_font = HudSkin.count_font
	face.variation_embolden = 0.41
	face.variation_transform = Transform2D(Vector2(1,0.16), Vector2.DOWN, Vector2.ZERO)
	return face


static func panel(color: Color, rim: Color, radius: int = 12) -> StyleBoxFlat:
	var style := TableStyle.panel(color)
	style.corner_radius_top_left = radius
	style.corner_radius_bottom_right = radius
	style.set_border_width_all(1)
	style.border_color = rim
	style.corner_detail = 9
	return style


static func box(parent: Control, rect: Rect2, color: Color, rim: Color, radius: int = 12) -> Panel:
	var result := Panel.new()
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.add_theme_stylebox_override("panel", panel(color, rim, radius))
	Layout.place(parent, result, rect)
	return result


static func label(parent: Control, caption: String, box_rect: Rect2, fs: int, color: Color = WHITE, font: Font = null, centered: bool = false) -> Label:
	var node := HudSkin.label(parent, caption, box_rect, fs, color, font if font != null else bold)
	if centered:
		node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return node


static func fit(node: Label, caption: String, fs: int) -> void:
	node.text = caption
	node.add_theme_font_size_override("font_size", TableStyle.fit(caption, node.get_theme_font("font"), fs, node.size.x - 3))


static func style(button: Button, fs: int, style_name: String = "") -> void:
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", bold)
	button.add_theme_font_size_override("font_size", fs)
	button.add_theme_stylebox_override("focus", panel(Color.TRANSPARENT, GOLD, 7))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var hot := state.begins_with("hover")
		var active := state.ends_with("pressed")
		var gold := (style_name == "gold" or active) and state != "disabled"
		var ruby := style_name.begins_with("ruby")
		var teal := style_name.begins_with("teal")
		var fg := INK if gold else WHITE if hot else (ROSE if ruby else TEAL_TEXT if teal else Color("#dcf1ff"))
		var bg := Color("#275784") if hot else Color("#14365a")
		if ruby:
			bg = Color("#a3303a") if hot else Color("#641b2b")
		elif teal:
			bg = Color("#1f7f86") if hot else Color("#0e4952")
		if style_name.ends_with("flat") and not hot:
			bg = Color.TRANSPARENT
		if state == "disabled":
			fg = Color("#c7a2a3") if ruby else Color("#93abc2")
			bg = Color("#38121e") if ruby else Color("#0a2a30") if teal else Color("#10223b")
		if gold:
			bg = Color("#ffe28b") if hot else GOLD
		var frame := StyleBoxTexture.new()
		frame.texture = preload("res://assets/gui/selection/plate.svg")
		frame.set_texture_margin(SIDE_LEFT, 12)
		frame.set_texture_margin(SIDE_RIGHT, mini(40, floori(button.size.x * 0.36)))
		frame.set_texture_margin(SIDE_TOP, 11)
		frame.set_texture_margin(SIDE_BOTTOM, 13)
		frame.set_content_margin_all(0)
		if button is OptionButton:
			frame.content_margin_left = 14
			frame.content_margin_right = 9
		frame.content_margin_bottom = 0 if active else 3
		frame.modulate_color = bg
		button.add_theme_stylebox_override(state, frame)
		button.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", fg)
		if state == "normal":
			button.add_theme_color_override("font_focus_color", fg)


static func button(parent: Control, caption: String, rect: Rect2, fs: int = 17, style_name: String = "") -> Button:
	var btn := Button.new()
	btn.text = caption
	btn.size = rect.size
	style(btn, fs, style_name)
	Layout.place(parent, btn, rect)
	return btn


## Two opposite rounded corners, like a printed hero card.
static func shape(rect: Rect2, radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array([Vector2(rect.end.x, rect.position.y)])
	for i in 13:
		pts.append(rect.end - Vector2.ONE * radius + Vector2.RIGHT.rotated(PI*i/24.0) * radius)
	pts.append(Vector2(rect.position.x, rect.end.y))
	for i in 13:
		pts.append(rect.position + Vector2.ONE * radius + Vector2.LEFT.rotated(PI*i/24.0) * radius)
	return pts


static func photo(node: CanvasItem, rect: Rect2, image: Texture2D, tint: Color = Color.WHITE) -> void:
	if image == null:
		node.draw_colored_polygon(shape(rect, 13), Color("#1a3b61"))
		return
	var pts := shape(rect, 13)
	var uvs := PackedVector2Array()
	var ratio := rect.size.aspect() / image.get_size().aspect()
	var crop := Vector2(minf(1, ratio), minf(1, 1.0 / ratio))
	for p in pts:
		uvs.append(((p - rect.position) / rect.size - Vector2.ONE * 0.5) * crop + Vector2.ONE * 0.5)
	node.draw_colored_polygon(pts, tint, uvs, image)


static func text(node: CanvasItem, font: Font, pos: Vector2, caption: String, fs: int, width: float, color: Color, centered: bool = false) -> void:
	fs = TableStyle.fit(caption, font, fs, width)
	node.draw_string(font, pos, caption, HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT, width, fs, color)
