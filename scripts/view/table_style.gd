class_name TableStyle
extends RefCounted
## Gemeinsame Typografie und Spielfarben für Karten, Storyline und Tableau.

# Als Originaldateien laden. Das vermeidet einen sporadischen Konflikt
# im parallelen Font-Import bei einer frischen Godot-Installation.
static var _agency: FontFile = _custom_font()
static var display_font: Font = _agency if _agency else _condensed("OpenSans-ExtraBoldItalic", 0.84)
static var name_font: Font = _agency if _agency else _condensed("OpenSans-ExtraBold", 0.78)
static var body_font: Font = _agency if _agency else _font("OpenSans-Semibold")
const SKINS := {
	"ruby": preload("res://assets/gui/ruby.svg"),
	"ice": preload("res://assets/gui/ice.svg"),
	"blue": preload("res://assets/gui/blue.svg"),
	"navy": preload("res://assets/gui/navy.svg")
}
const NAVY := Color("#0c3158")
const LILAC := Color("#aeaaff")
# Paths, not preloaded textures: only actors actually used need full art.
const PORTRAITS := {
	"red_skull": "res://assets/textures/red_skull/back.webp",
	"taskmaster": "res://assets/textures/taskmaster/back.webp",
	"iron_man": "res://assets/heroes/iron_man/turn.webp",
	"black_widow": "res://assets/heroes/black_widow/turn.webp",
	"ultron": "res://assets/textures/turns/ultron.webp"
}
## Who has no portrait of their own is seen by this picture in the menus.
const MENU_PORTRAITS := {"horsemen": "res://assets/textures/horsemen/death/back.webp"}
const PAPER := Color("#edf6ff")
const MUTED := Color("#bde4ff")
const GOLD := Color("#ffcf52")
const INK := Color("#091420")
const RULE := Color("#386995")


static var _custom_textures: Dictionary = {}

static func hero_art(relative: String) -> Texture2D:
	var packaged := "res://assets/textures/" + relative
	if ResourceLoader.exists(packaged):
		return load(packaged) as Texture2D
	if _custom_textures.has(relative):
		var existing := (_custom_textures[relative] as WeakRef).get_ref() as Texture2D
		if existing != null:
			return existing
		_custom_textures.erase(relative)
	var base := OS.get_data_dir()
	if OS.get_name() == "Windows" and not OS.get_environment("APPDATA").is_empty():
		base = OS.get_environment("APPDATA")
	var path := base.path_join("Marvel United").path_join("Hero Art").path_join(relative)
	if not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		return null
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	# Keep no strong reference to unused custom art across matches.
	_custom_textures[relative] = weakref(tex)
	return tex


## Canonical per-hero layout, with compatibility for the previously supplied local art pack.
static func hero_texture(id: String, relative: String) -> Texture2D:
	var root := "res://assets/heroes/" + id + "/"
	var stems: Array[String] = [relative.get_basename()]
	var title := id.capitalize().replace(" ", "_")
	var dashed := title.replace("_", "-")
	var legacy_stems: Array[String] = []
	if relative.get_file().get_basename() == "portrait":
		stems.append_array([title + "_Back", dashed + "_Back", title + "_Hero", dashed + "_Hero"])
		legacy_stems.append("portraits/" + id)
	elif relative.begins_with("cards/"):
		var number := relative.get_file().get_basename().to_int()
		if number > 0:
			stems.append_array(["cards/%d" % number, "cards/%s_%d" % [title, number],
				"cards/%s_%d" % [dashed, number], "cards/%s_%d" % [id, number]])
			legacy_stems.append("cards/%s_%d" % [id, number])
	# Godot's imported textures work in both the editor and exported EXE.
	for stem in stems:
		for ext in ["webp", "png", "jpg", "jpeg", "PNG", "JPG", "WEBP"]:
			var packaged: String = root + stem + "." + str(ext)
			if ResourceLoader.exists(packaged):
				return load(packaged) as Texture2D
	for stem in legacy_stems:
		for ext in ["webp", "png", "jpg", "jpeg", "PNG", "JPG", "WEBP"]:
			var texture: Texture2D = hero_art(stem + "." + str(ext))
			if texture != null:
				return texture
	return null


## Menu artwork is a small build-generated thumbnail, with full-size fallbacks for editor use.
static func selection_portrait_path(id: String, preview := true) -> String:
	var paths: Array[String] = [
		"res://assets/heroes/%s/turn.webp" % id,
		"res://assets/heroes/%s/portrait.webp" % id,
		"res://assets/heroes/%s/portrait.png" % id,
		"res://assets/heroes/%s/portrait.jpg" % id,
		"res://assets/heroes/%s/portrait.jpeg" % id,
		"res://assets/textures/%s/back.webp" % id,
		"res://assets/textures/%s/back.tres" % id,
		"res://assets/textures/turns/%s.webp" % id,
		"res://assets/textures/portraits/%s.png" % id]
	if MENU_PORTRAITS.has(id):
		paths.append(MENU_PORTRAITS[id])
	if preview:
		paths.push_front("res://assets/previews/%s.webp" % id)
	for path in paths:
		if ResourceLoader.exists(path):
			return path
	return ""

## HUD labels are only 51-65 logical pixels; use a compact thumbnail when available.
static func hud_portrait(id: String) -> Texture2D:
	var path := "res://assets/previews/%s.webp" % id
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return portrait(id)


static func portrait(id: String) -> Texture2D:
	if PORTRAITS.has(id) and ResourceLoader.exists(PORTRAITS[id]):
		return load(PORTRAITS[id]) as Texture2D
	var back := "res://assets/textures/%s/back.webp" % id
	if ResourceLoader.exists(back):
		return load(back) as Texture2D
	var region := "res://assets/textures/%s/back.tres" % id
	if ResourceLoader.exists(region):
		var atlas: AtlasTexture = load(region)
		# Atlas crops can inherit blank mip levels, making small portraits black.
		var pixels := atlas.get_image()
		pixels.clear_mipmaps()
		pixels.generate_mipmaps()
		return ImageTexture.create_from_image(pixels)
	return hero_texture(id, "portrait.webp")


## The file portrait() reads, for those who load it in a thread. Empty where the picture has to be
## put together first.
static func portrait_path(id: String) -> String:
	if PORTRAITS.has(id) and ResourceLoader.exists(PORTRAITS[id]):
		return PORTRAITS[id]
	if ResourceLoader.exists("res://assets/textures/%s/back.webp" % id):
		return "res://assets/textures/%s/back.webp" % id
	if ResourceLoader.exists("res://assets/textures/%s/back.tres" % id):
		return ""
	for ending: String in ["webp", "png", "jpg", "jpeg"]:
		var path := "res://assets/heroes/%s/portrait.%s" % [id, ending]
		if ResourceLoader.exists(path):
			return path
	return ""


static func menu_portrait_path(id: String) -> String:
	return MENU_PORTRAITS[id] if MENU_PORTRAITS.has(id) else portrait_path(id)


static func _custom_font() -> FontFile:
	for path in ["user://custom_assets/AgencyFB-Bold.ttf","res://assets/fonts/AgencyFB-Bold.ttf"]:
		if path.begins_with("res://") and ResourceLoader.exists(path):
			return _even((load(path) as FontFile).data)
		if FileAccess.file_exists(path):
			return _even(FileAccess.get_file_as_bytes(path))
	return null


## Agency without its pair distances: a few of them are broken and tear words such as "Wähle"
## or "nächsten" apart. Every font made from this one keeps that. Other scripts for signs that
## Agency does not have.
static func _even(file: PackedByteArray) -> FontFile:
	var font := FontFile.new()
	font.data = _without(file, BOXES)
	font.fallbacks = [_font("OpenSans-Semibold")]
	font.opentype_feature_overrides = {TextServerManager.get_primary_interface().name_to_tag("kern"): 0}
	return font


## Agency draws these as an empty box.
const BOXES := "¦¬²³¹¼½¾×÷"


## A font file (as loaded, never on the disk) that does not know the characters in `signs`: they
## come from the fallback then. It only empties their entries in the list of characters ("cmap",
## format 4); a file built in another way comes back unchanged.
static func _without(file: PackedByteArray, signs: String) -> PackedByteArray:
	var data := file.duplicate()
	var word := func(at: int) -> int: return data[at] << 8 | data[at + 1] if at + 1 < data.size() else 0
	var long := func(at: int) -> int: return word.call(at) << 16 | word.call(at + 2)
	for i: int in word.call(4):
		var entry := 12 + 16 * i
		if data.slice(entry, entry + 4).get_string_from_ascii() != "cmap":
			continue
		var cmap: int = long.call(entry + 8)
		for k: int in word.call(cmap + 2):
			var table: int = cmap + long.call(cmap + 8 + 8 * k)
			if word.call(table) != 4:
				continue
			# One after the other: ends, starts, deltas and offsets of the ranges of characters.
			var size: int = word.call(table + 6)
			for at in range(table + 14, table + 14 + size, 2):
				var offset: int = word.call(at + 2 + 3 * size)
				for sign_ in signs:
					var code := sign_.unicode_at(0)
					var from: int = word.call(at + 2 + size)
					var place := at + 2 + 3 * size + offset + 2 * (code - from)
					if offset > 0 and code >= from and code <= word.call(at) and place + 1 < data.size():
						data[place] = 0
						data[place + 1] = 0
	return data


static func _font(file_name: String) -> FontFile:
	var font := FontFile.new()
	font.data = FileAccess.get_file_as_bytes("res://assets/fonts/%s.ttf" % file_name)
	return font


static func _condensed(file_name: String, width: float) -> FontVariation:
	var font := FontVariation.new()
	font.base_font = _font(file_name)
	font.spacing_glyph = -1
	font.variation_transform = Transform2D(Vector2(width,0), Vector2.DOWN, Vector2.ZERO)
	return font


static func skin(variant: String, padding := 10, brightness := 1.0) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = SKINS[variant]
	style.modulate_color = Color(brightness,brightness,brightness)
	style.set_texture_margin_all(24)
	style.set_content_margin_all(padding)
	style.content_margin_top = padding * 0.65
	style.content_margin_bottom = padding * 0.65 + 4
	return style


static func button_skin(button: BaseButton, variant := "ice", font_size := 19) -> void:
	var color := NAVY if variant == "ice" else Color.WHITE
	button.add_theme_font_override("font",display_font)
	button.add_theme_font_size_override("font_size",font_size)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		var brightness := 1.14 if state.begins_with("hover") else 1.0
		var pressed: bool = "pressed" in state
		var face := "blue" if pressed and variant == "ice" else variant
		var box := skin(face, 14, brightness)
		if state == "disabled":
			box.modulate_color = Color(0.66,0.72,0.85,0.78)
		button.add_theme_stylebox_override(state,box)
		var prop: String = "font_color" if state == "normal" else "font_" + state + "_color"
		button.add_theme_color_override(prop, Color.WHITE if pressed else color)


static func panel(color: Color, padding := 0, radius := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_content_margin_all(padding)
	style.set_corner_radius_all(radius)
	return style


static func fit(text: String, font: Font, fs: int, width: float) -> int:
	while fs > 11 and font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x > width:
		fs -= 1
	return fs


static func title(text: String, size: int, color := PAPER) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", display_font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


static func icon(texture: Texture2D, width: int) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(width,width)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = body_font
	t.default_font_size = 15
	t.set_font("bold_font", "RichTextLabel", name_font)
	t.set_color("default_color", "RichTextLabel", PAPER)
	t.set_color("font_color", "Button", NAVY)
	t.set_color("font_hover_color", "Button", INK)
	t.set_color("font_pressed_color", "Button", PAPER)
	t.set_color("font_hover_pressed_color", "Button", PAPER)
	t.set_font("font","Button",name_font)
	t.set_font_size("font_size","Button",18)
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		t.set_stylebox(state, "Button", skin("blue" if "pressed" in state else "ice",12,1.08 if state == "hover" else 1.0))
	var focus := panel(Color.TRANSPARENT,0,4)
	focus.border_color = GOLD
	focus.set_border_width_all(2)
	t.set_stylebox("focus","Button",focus)
	t.set_stylebox("panel","PopupMenu",skin("navy",14))
	t.set_stylebox("hover","PopupMenu",panel(Color("#366eac"),5))
	t.set_stylebox("panel","TooltipPanel",tooltip_panel())
	t.set_font("font","TooltipLabel",body_font)
	t.set_font_size("font_size","TooltipLabel",19)
	t.set_color("font_color","TooltipLabel",PAPER)
	t.set_stylebox("panel","AcceptDialog",skin("navy",14))
	return t


## Compact button artwork uses its own nine-slice margins.
static func compact_button(button: BaseButton, gear: bool) -> void:
	button.add_theme_font_override("font",display_font)
	button.add_theme_font_size_override("font_size",18)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.focus_mode = Control.FOCUS_NONE
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		var box := StyleBoxTexture.new()
		var dark: bool = gear or "pressed" in state
		box.texture = preload("res://assets/gui/compact_blue.svg") if dark else preload("res://assets/gui/compact_ice.svg")
		box.set_texture_margin_all(12)
		box.set_content_margin_all(8)
		box.content_margin_left = 10
		box.content_margin_right = 10
		box.modulate_color = Color(1.13,1.13,1.13) if state.begins_with("hover") else Color.WHITE
		if state == "disabled":
			box.modulate_color = Color(0.65,0.71,0.8,0.8)
		button.add_theme_stylebox_override(state,box)
		var prop: String = "font_color" if state == "normal" else "font_" + str(state) + "_color"
		button.add_theme_color_override(prop,Color.WHITE if dark else NAVY)
	button.add_theme_stylebox_override("focus",StyleBoxEmpty.new())


static func tooltip_panel() -> StyleBoxFlat:
	var box := panel(Color("#0b2749"),16,7)
	box.set_border_width_all(2)
	box.border_color = Color("#84c4f3")
	box.shadow_size = 5
	box.shadow_color = Color(0,0,0,0.48)
	box.shadow_offset = Vector2(0,3)
	return box


static func readable_tooltip(for_text: String) -> Control:
	var panel_box := PanelContainer.new()
	panel_box.add_theme_stylebox_override("panel",tooltip_panel())
	panel_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := Label.new()
	label.text = for_text
	label.custom_minimum_size.x = 354
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font",body_font)
	label.add_theme_font_size_override("font_size",20)
	label.add_theme_color_override("font_color",PAPER)
	label.add_theme_constant_override("line_spacing",4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if WipSettings.enabled(WipSettings.GLASS_HUD):
		var glass := StyleBoxFlat.new()
		glass.bg_color = Color(0.022,0.044,0.088,0.96)
		glass.border_color = Color(0.55,0.85,1.0,0.45)
		glass.set_border_width_all(1)
		glass.set_corner_radius_all(3)
		glass.set_content_margin_all(13)
		panel_box.add_theme_stylebox_override("panel",glass)
		# The engine puts it into a popup with a frame of its own.
		panel_box.tree_entered.connect(func() -> void:
			var popup := panel_box.get_parent() as PopupPanel
			if popup != null:
				popup.add_theme_stylebox_override("panel",StyleBoxEmpty.new()))
		label.add_theme_font_override("font",_font("OpenSans-Semibold"))
		label.add_theme_font_size_override("font_size",16)
		label.custom_minimum_size.x = minf(320.0,ceilf(label.get_theme_font("font").get_multiline_string_size(for_text,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)+2.0)
	panel_box.add_child(label)
	return panel_box
