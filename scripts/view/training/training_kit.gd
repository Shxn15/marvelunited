extends RefCounted
## Building blocks of the training room, all made from the HUD artwork in
## assets/gui/hud (window_dark, panel_dark, btn_paper, btn_primary, choice, action,
## the symbol stickers and the vertical scrollbar).

const INK := HudSkin.INK
const PAPER := HudSkin.PAPER
const SKY := Color("#8bd9ff")
const GOLD := Color("#ffcf52")
const RUBY := Color("#ff8f7a")
const DIM := Color("#7fa6c9")
const STICKERS := {
	Sym.MOVE: "move_sticker", Sym.ATTACK: "attack_sticker",
	Sym.HEROIC: "heroic_sticker", Sym.WILD: "wild_sticker"
}
const SYMBOL_NAMES := {
	Sym.MOVE: "Bewegung", Sym.ATTACK: "Angriff", Sym.HEROIC: "Heldentat", Sym.WILD: "Joker"
}
## Nine-slice margins (texture pixels) that keep the bevels of each artwork intact.
const SLICES := {
	"btn_paper": [0, 0, 0, 0], "btn_primary": [0, 0, 0, 0],
	"choice": [16, 12, 24, 14], "action": [20, 16, 26, 18],
	"panel_dark": [66, 31, 82, 61], "window_dark": [140, 63, 151, 80]
}


const PAD := Vector4(14, 8, 14, 8)


static func style(key: String, frame: String = "", pad: Vector4 = PAD, tint := Color.WHITE) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = HudSkin.art(key if frame.is_empty() else key + "_" + frame)
	var m: Array = SLICES.get(key, [8, 8, 8, 8])
	box.set_texture_margin(SIDE_LEFT, m[0])
	box.set_texture_margin(SIDE_TOP, m[1])
	box.set_texture_margin(SIDE_RIGHT, m[2])
	box.set_texture_margin(SIDE_BOTTOM, m[3])
	box.content_margin_left = pad.x
	box.content_margin_top = pad.y
	box.content_margin_right = pad.z
	box.content_margin_bottom = pad.w
	box.modulate_color = tint
	return box


## kind: "paper" (white), "primary" (red), "chip" (white, compact), "tab" (navy),
## "tab_red" (navy, red when selected).
static func button(text: String, kind := "paper", fs := 17) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", HudSkin.heading)
	b.add_theme_font_size_override("font_size", fs)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	match kind:
		"primary":
			_skin(b, "btn_primary", {"normal": "normal", "hover": "hover", "pressed": "pressed", "disabled": "disabled"}, PAPER, Vector4(18, 8, 26, 11))
		"chip":
			_skin(b, "choice", {"normal": "normal", "hover": "pressed", "pressed": "hover", "disabled": "disabled"}, INK, Vector4(12, 5, 18, 7))
		"tab", "tab_red":
			var selected := "selected" if kind == "tab_red" else "hover"
			_skin(b, "action", {"normal": "normal", "hover": "pressed", "pressed": selected, "disabled": "disabled"}, PAPER, Vector4(14, 6, 20, 8))
			b.toggle_mode = true
		_:
			_skin(b, "btn_paper", {"normal": "normal", "hover": "hover", "pressed": "pressed", "disabled": "disabled"}, INK, Vector4(18, 8, 26, 11))
	if kind in ["paper", "primary"]:
		# The 2x artwork is stretched as a whole (like HudSkin.button), so keep its proportions.
		var width := HudSkin.heading.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		b.custom_minimum_size = Vector2(maxf(width + 64.0, 120.0), 46)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


## Small square −/+ button on the compact HUD artwork.
static func square(text: String) -> Button:
	var b := Button.new()
	b.text = text
	TableStyle.compact_button(b, false)
	b.add_theme_font_size_override("font_size", 24)
	b.custom_minimum_size = Vector2(46, 40)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


static func _skin(b: Button, key: String, frames: Dictionary, color: Color, pad: Vector4) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var frame: String = frames["pressed" if state == "hover_pressed" else state]
		b.add_theme_stylebox_override(state, style(key, frame, pad))
		var prop: String = "font_color" if state == "normal" else "font_" + str(state) + "_color"
		b.add_theme_color_override(prop, color)
	b.add_theme_color_override("font_disabled_color", Color(color, 0.55))
	b.add_theme_color_override("font_focus_color", color)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


## Chip that shows the current choice (yellow) instead of the hover colour.
static func chip(text: String, active: bool, fs := 15) -> Button:
	var b := button(text, "chip", fs)
	if active:
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(state, style("choice", "hover", Vector4(12, 5, 18, 7)))
	return b


## Checkbox on the HUD check artwork; on_toggle(pressed) runs on a click.
static func check(text: String, on: bool, on_toggle: Callable, fs := 18) -> CheckBox:
	var box := CheckBox.new()
	box.text = text
	box.button_pressed = on
	box.focus_mode = Control.FOCUS_NONE
	box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	box.add_theme_font_override("font", HudSkin.heading)
	box.add_theme_font_size_override("font_size", fs)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		box.add_theme_color_override(state, PAPER)
	box.add_theme_color_override("font_disabled_color", DIM)
	box.add_theme_constant_override("h_separation", 10)
	for icon_name in ["checked", "checked_disabled"]:
		box.add_theme_icon_override(icon_name, HudSkin.art("check_on_normal"))
	for icon_name in ["unchecked", "unchecked_disabled"]:
		box.add_theme_icon_override(icon_name, HudSkin.art("check_off_normal"))
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		box.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	box.toggled.connect(on_toggle)
	return box


static func label(text: String, fs := 17, color := PAPER, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font if font != null else HudSkin.heading)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func note(text: String, fs := 15) -> Label:
	var l := label(text, fs, DIM, TableStyle.body_font)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 120
	return l


## Framed group with a heading; returns the container for its content.
static func section(parent: Control, title: String, extra: Control = null) -> VBoxContainer:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", style("panel_dark", "", Vector4(20, 12, 20, 16)))
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(frame)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 9)
	frame.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	box.add_child(head)
	var marks := TextureRect.new()
	marks.texture = HudSkin.art("mark")
	marks.modulate = Color("#337abb")
	marks.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(marks)
	var caption := label(title, 19, SKY)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(caption)
	if extra != null:
		head.add_child(extra)
	return box


static func row(parent: Control, separation := 8) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", separation)
	parent.add_child(r)
	return r


static func flow(parent: Control, separation := 8) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", separation)
	f.add_theme_constant_override("v_separation", separation)
	parent.add_child(f)
	return f


static func icon(texture: Texture2D, edge: int) -> TextureRect:
	var t := TextureRect.new()
	t.texture = texture
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(edge, edge)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func sticker(symbol: String, edge := 34) -> TextureRect:
	return icon(HudSkin.art(STICKERS.get(symbol, "wild_sticker")), edge)


## [icon] Title   [−]  value  [+]
static func stepper(parent: Control, title: String, value: String, picture: Texture2D, on_minus: Callable, on_plus: Callable, can_minus := true, can_plus := true) -> HBoxContainer:
	var r := row(parent, 10)
	r.custom_minimum_size.y = 42
	if picture != null:
		r.add_child(icon(picture, 34))
	var t := label(title, 18)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	r.add_child(t)
	var minus := square("−")
	minus.disabled = not can_minus
	minus.tooltip_text = "Weniger"
	minus.pressed.connect(on_minus)
	r.add_child(minus)
	var v := label(value, 24, PAPER, HudSkin.count_font)
	v.custom_minimum_size.x = 70
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	r.add_child(v)
	var plus := square("+")
	plus.disabled = not can_plus
	plus.tooltip_text = "Mehr"
	plus.pressed.connect(on_plus)
	r.add_child(plus)
	return r


static func scroll(parent: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	HudSkin.scrollbar(s.get_v_scroll_bar())
	parent.add_child(s)
	return s


static func portrait(id: String, warm: bool, edge := 78.0) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(edge, edge)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p := HudSkin.Portrait.new(id, warm)
	p.scale = Vector2.ONE * (edge / 78.0)
	holder.add_child(p)
	return holder


## Path of the art a card, threat or location definition shows (packaged or custom).
static func art_path(path: String) -> String:
	return path if not path.is_empty() and ResourceLoader.exists(path) else ""


static func location_art(entry: Dictionary) -> String:
	var preview := "res://assets/previews/locations/%s.webp" % str(entry.get("id", ""))
	return preview if ResourceLoader.exists(preview) else art_path(str(entry.get("texture", "")))


## Picture tile: image (loaded in the background), caption and an optional badge.
## state: "" normal, "selected" (gold frame), "locked" (dimmed, not clickable).
static func tile(image: Variant, caption: String, edge: Vector2, state := "", badge := "") -> Button:
	var b := Button.new()
	b.custom_minimum_size = edge
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.clip_contents = true
	var frame := TableStyle.panel(Color("#0b2749"), 0, 6)
	frame.set_border_width_all(3)
	frame.border_color = GOLD if state == "selected" else Color("#2f5d8c")
	var hover := frame.duplicate() as StyleBoxFlat
	hover.border_color = GOLD if state == "selected" else SKY
	hover.bg_color = Color("#123a66")
	b.add_theme_stylebox_override("normal", frame)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("disabled", frame)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var pic := LazyImage.new()
	pic.position = Vector2(4, 4)
	pic.size = edge - Vector2(8, 34 if not caption.is_empty() else 8)
	if image is Texture2D:
		pic.texture = image
	elif image is String:
		pic.path = image
	b.add_child(pic)
	if not caption.is_empty():
		var c := label(caption, TableStyle.fit(caption, HudSkin.heading, 16, edge.x - 12), PAPER)
		c.position = Vector2(6, edge.y - 30)
		c.size = Vector2(edge.x - 12, 26)
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.clip_text = true
		b.add_child(c)
	if not badge.is_empty():
		var tag := PanelContainer.new()
		tag.add_theme_stylebox_override("panel", TableStyle.panel(Color(GOLD if state == "selected" else Color("#0b2749"), 0.94), 4, 5))
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.position = Vector2(8, 8)
		tag.add_child(label(badge, 14, INK if state == "selected" else PAPER))
		b.add_child(tag)
	if state == "locked":
		b.disabled = true
		b.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN
		pic.modulate = Color(0.45, 0.5, 0.6)
	return b


## TextureRect that loads its texture on a worker thread, so big grids open at once.
class LazyImage extends TextureRect:
	var path := ""

	func _init() -> void:
		expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		if path.is_empty() or texture != null:
			set_process(false)
			return
		if ResourceLoader.has_cached(path):
			texture = load(path)
			set_process(false)
			return
		if ResourceLoader.load_threaded_request(path) != OK:
			set_process(false)

	func _process(_delta: float) -> void:
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			texture = ResourceLoader.load_threaded_get(path) as Texture2D
			set_process(false)
		elif status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			set_process(false)
