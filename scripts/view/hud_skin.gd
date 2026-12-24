class_name HudSkin
extends RefCounted
## 1920 × 1080 layout units. Fixed artwork is 2x, native nine-slices and knobs are 1x.
## Only fixed UI pieces are cached. Cast portraits live with their controls.

# The packaged Agency typeface has a broken multiplication glyph.
static var count_font := TableStyle._font("BarlowCondensed-Bold")
const INK := Color("#061329")
const PAPER := Color("#f2fcff")
const SCALE := 1600.0 / 1920.0
const BASE := "res://assets/gui/hud/"
const ACCENTS := {"miles_morales": Color("#354264"), "spider_man": Color("#f42137")}
# Horizontal centre and width of the face crop, as fractions of the source width.
## Portrait width inside the frame (small, large) where the art needs more room.
const SPANS := {"ultron": Vector2(59.0, 73.0)}
const CROP := {
	"miles_morales": Vector2(0.405, 0.81), "spider_man": Vector2(0.62, 0.94),
	"ultron": Vector2(0.52, 0.87), "black_panther": Vector2(0.62, 0.89),
	"black_widow": Vector2(0.58, 0.99), "iron_man": Vector2(0.55, 0.82),
	"captain_marvel": Vector2(0.54, 0.92), "gamora": Vector2(0.62, 0.88),
	"shuri": Vector2(0.45, 0.86), "star_lord": Vector2(0.40, 0.86),
	"thor": Vector2(0.57, 0.9), "red_skull": Vector2(0.56, 0.84),
	"winter_soldier": Vector2(0.41, 0.88), "taskmaster": Vector2(0.51, 0.91)
}
# Alpha apertures of story_mask and portrait_mask, in the template's units.
const MINI := [Vector2(12,5),Vector2(51,5),Vector2(51,14),Vector2(54,17),
	Vector2(54,55),Vector2(47,62),Vector2(37,62),Vector2(32,67),
	Vector2(12,67),Vector2(5,60),Vector2(5,12)]
const LARGE := [Vector2(14,6),Vector2(65,6),Vector2(72,13),Vector2(72,50),
	Vector2(66,56),Vector2(66,64),Vector2(57,73),Vector2(13,73),
	Vector2(5,65),Vector2(5,15)]
static var _pieces := {}
static var heading := _headline(false)
static var italic := _headline(true)


static func _headline(slanted: bool) -> FontVariation:
	var face_font := FontVariation.new()
	face_font.base_font = TableStyle.name_font
	face_font.variation_embolden = 0.2
	# The first axis carries the slant; on the second one every letter would climb by itself.
	face_font.variation_transform = Transform2D(Vector2(1.14,0.13 if slanted else 0.0),Vector2.DOWN,Vector2.ZERO)
	return face_font


static func art(key: String) -> Texture2D:
	if not _pieces.has(key):
		_pieces[key] = load(BASE + key + ".png")
	return _pieces[key]


static func picture(parent: Control, texture: Texture2D, box: Rect2) -> TextureRect:
	var result := TextureRect.new()
	result.texture = texture
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	result.position = box.position
	result.size = box.size
	parent.add_child(result)
	return result


static func panel(key: String) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = art(key)
	style.set_content_margin_all(0)
	match key:
		"window_dark": _slice(style,140,63,151,80)
		"panel_dark": _slice(style,66,31,82,61)
		"slider_track": _slice(style,9,4,9,4)
		"slider_fill_sky": _slice(style,6,3,6,3)
	return style


static func _slice(style: StyleBoxTexture, left: int, top: int, right: int, bottom: int) -> void:
	style.set_texture_margin(SIDE_LEFT,left)
	style.set_texture_margin(SIDE_TOP,top)
	style.set_texture_margin(SIDE_RIGHT,right)
	style.set_texture_margin(SIDE_BOTTOM,bottom)


## A small plate for one or two lines, `margins` as left, top, right and bottom.
static func plate(node: PanelContainer, margins: Vector4) -> void:
	var style := panel("panel_dark")
	_slice(style, 64, 30, 80, 30)
	style.content_margin_left = margins.x
	style.content_margin_top = margins.y
	style.content_margin_right = margins.z
	style.content_margin_bottom = margins.w
	node.add_theme_stylebox_override("panel", style)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# With mipmaps a thin line appears where the slices of the artwork meet.
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://scripts/view/plate.gdshader")
	node.material = ink
	var fit := func() -> void: ink.set_shader_parameter("height", maxf(1.0, node.size.y))
	node.resized.connect(fit)
	fit.call()


static func mark(parent: Control, pos: Vector2, color: Color) -> TextureRect:
	var slashes := picture(parent,art("mark"),Rect2(pos,Vector2(20,9)))
	slashes.modulate = color
	return slashes


static func button(btn: Button, key: String, fs: int, color: Color = PAPER) -> void:
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_override("font", heading)
	btn.add_theme_font_size_override("font_size", fs)
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var frame := "pressed" if state == "hover_pressed" else str(state)
		var style := panel(key + "_" + frame)
		style.content_margin_bottom = 0 if frame == "pressed" else 3
		if key == "log_icon":
			style.content_margin_left = 31
		elif key == "choice":
			style.content_margin_left = 48
			style.content_margin_right = 28
		elif key == "btn_primary":
			style.content_margin_right = 24
		btn.add_theme_stylebox_override(state,style)
		btn.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color",color)
	btn.add_theme_color_override("font_focus_color",color)


## A button looks as below the pointer, although that is elsewhere (the bot shows its choice).
static func light(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal", btn.get_theme_stylebox("hover"))
	btn.modulate = Color(1.15, 1.08, 0.8)


static func label(parent: Control, text: String, box: Rect2, fs: int, color: Color = PAPER, font: Font = null) -> Label:
	var typeface: Font = font if font != null else heading
	var result := TableStyle.title(text,TableStyle.fit(text,typeface,fs,box.size.x),color)
	result.add_theme_font_override("font",typeface)
	result.clip_text = true
	result.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.position = box.position
	result.size = box.size
	parent.add_child(result)
	return result


static func portrait(id: String) -> Texture2D:
	var path := TableStyle.selection_portrait_path(id)
	return load(path) as Texture2D if not path.is_empty() and not path.ends_with(".tres") else TableStyle.hud_portrait(id)


static func face(canvas: CanvasItem, id: String, image: Texture2D, offset: Vector2, mini := false) -> void:
	var shape := PackedVector2Array()
	var uv := PackedVector2Array()
	var crop: Vector2 = CROP.get(id,Vector2(0.5,1.0))
	var origin := Vector2(29.5,3.7) if mini else Vector2(39,5)
	var spans: Vector2 = SPANS.get(id, Vector2(54.0, 66.0))
	var span := spans.x if mini else spans.y
	var dims := image.get_size() if image != null else Vector2.ONE
	for point: Vector2 in (MINI if mini else LARGE):
		shape.append(point + offset)
		var source := (point-origin) * (crop.y / span) * Vector2(1.0,dims.x/dims.y)
		uv.append((source + Vector2(crop.x,0)).clamp(Vector2.ZERO,Vector2.ONE))
	canvas.draw_colored_polygon(shape,INK)
	if image != null:
		canvas.draw_colored_polygon(shape,Color.WHITE,uv,image)


class Portrait extends Control:
	var actor_id: String
	var photo: Texture2D
	var frame: Texture2D

	func _init(id: String, warm: bool) -> void:
		actor_id = id
		photo = HudSkin.portrait(id)
		frame = HudSkin.art("portrait_frame_ruby" if warm else "portrait_frame_arctic")
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		size = Vector2(78,78)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		HudSkin.face(self,actor_id,photo,Vector2.ZERO)
		draw_texture_rect(frame,Rect2(Vector2.ZERO,size),false)


static func scrollbar(bar: VScrollBar) -> void:
	bar.custom_minimum_size.x = 14
	for state in ["scroll","scroll_focus","grabber","grabber_highlight","grabber_pressed"]:
		var id := "scroll_track_v"
		if state.begins_with("grabber"):
			id = "scroll_thumb_v_" + str({"grabber":"normal","grabber_highlight":"hover","grabber_pressed":"pressed"}[state])
		var style := panel(id)
		_slice(style,0,18,0,18)
		bar.add_theme_stylebox_override(state,style)


static func slider(control: HSlider) -> void:
	var track := panel("slider_track")
	track.content_margin_top = 7
	track.content_margin_bottom = 7
	control.add_theme_stylebox_override("slider",track)
	for state in ["grabber_area","grabber_area_highlight"]:
		control.add_theme_stylebox_override(state,panel("slider_fill_sky"))
	control.add_theme_icon_override("grabber",art("slider_knob_normal"))
	control.add_theme_icon_override("grabber_highlight",art("slider_knob_hover"))


static func menu(popup: PopupMenu) -> void:
	var style := panel("panel_dark")
	style.set_content_margin_all(17)
	popup.add_theme_stylebox_override("panel",style)
	popup.add_theme_font_override("font",heading)
	popup.add_theme_constant_override("v_separation",5)
	popup.add_theme_constant_override("h_separation",8)
	for id in ["checked","unchecked","radio_checked","radio_unchecked"]:
		var shape := "radio" if id.begins_with("radio") else "check"
		popup.add_theme_icon_override(id,art(shape + ("_off_normal" if "unchecked" in id else "_on_normal")))


static func dialog(window: AcceptDialog) -> void:
	var border := StyleBoxFlat.new()
	border.bg_color = Color("#071a35")
	border.set_expand_margin_all(4)
	border.expand_margin_top = 31
	window.add_theme_stylebox_override("embedded_border",border)
	window.add_theme_font_override("title_font",heading)
	window.add_theme_font_size_override("title_font_size",19)
	var style := panel("panel_dark")
	style.set_content_margin_all(21)
	window.add_theme_stylebox_override("panel",style)
	var ok := window.get_ok_button()
	button(ok,"btn_paper",17,INK)
	for state in ["normal","pressed","hover","hover_pressed","disabled"]:
		var skin := ok.get_theme_stylebox(state)
		skin.content_margin_left = 38
		skin.content_margin_right = 38
	ok.custom_minimum_size.y = 35
